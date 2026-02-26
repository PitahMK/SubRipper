import Foundation
import CoreMedia
import CoreGraphics

public actor SubtitleProcessor {
    private let frameInterval: TimeInterval
    private let extractionStrategy: FrameExtractor.ExtractionStrategy
    private let languages: [String]
    private let skipDuplicates: Bool
    private let filterConfig: SmartTextFilter.FilterConfiguration
    private let progressReporter: ProgressReporter?
    private weak var delegate: UIProgressDelegate?
    private let smartFilter: SmartTextFilter  // For better similarity checking

    public init(
        frameInterval: TimeInterval,
        languages: [String],
        skipDuplicates: Bool,
        filterConfig: SmartTextFilter.FilterConfiguration = .default,
        progressReporter: ProgressReporter? = nil,
        delegate: UIProgressDelegate? = nil
    ) {
        self.frameInterval = frameInterval
        self.extractionStrategy = .fixedInterval(frameInterval)
        self.languages = languages
        self.skipDuplicates = skipDuplicates
        self.filterConfig = filterConfig
        self.progressReporter = progressReporter
        self.delegate = delegate
        self.smartFilter = SmartTextFilter(config: filterConfig)
    }

    public init(
        extractionStrategy: FrameExtractor.ExtractionStrategy,
        languages: [String],
        skipDuplicates: Bool,
        filterConfig: SmartTextFilter.FilterConfiguration = .default,
        progressReporter: ProgressReporter? = nil,
        delegate: UIProgressDelegate? = nil
    ) {
        // For backward compatibility with frameInterval property
        switch extractionStrategy {
        case .fixedInterval(let interval):
            self.frameInterval = interval
        case .adaptive:
            self.frameInterval = 0.5 // Default value, not used with adaptive
        }
        self.extractionStrategy = extractionStrategy
        self.languages = languages
        self.skipDuplicates = skipDuplicates
        self.filterConfig = filterConfig
        self.progressReporter = progressReporter
        self.delegate = delegate
        self.smartFilter = SmartTextFilter(config: filterConfig)
    }

    public func process(inputURL: URL, outputURL: URL? = nil) async throws -> [SubtitleEntry] {
        // Initialize services
        let opLogger = OperationalLogger()
        let frameExtractor = try await FrameExtractor(videoURL: inputURL)
        let textRecognizer = TextRecognizer(languages: languages, filterConfig: filterConfig, logger: opLogger)
        let srtGenerator = SRTGenerator()

        // Get video duration for progress reporting
        let duration = try await frameExtractor.getDuration()
        await progressReporter?.start(totalDuration: duration)
        await delegate?.didUpdateProgress(current: 0, total: duration, percentage: 0)

        // Log extraction start
        let strategyName: String
        switch extractionStrategy {
        case .fixedInterval(let interval):
            strategyName = "Fixed Interval (\(String(format: "%.1fs", interval)))"
        case .adaptive(let config):
            strategyName = "Adaptive (\(Int(config.changeThreshold * 100))% threshold)"
        }
        await opLogger.logExtractionStart(duration: duration, strategy: strategyName)

        // Process frames and track subtitle durations
        var subtitleEntries: [SubtitleEntry] = []
        var index = 1

        // Track the current active subtitle
        var currentSubtitle: PendingSubtitle?

        let frameStream = try await frameExtractor.extractFrames(strategy: extractionStrategy, logger: opLogger)

        for await (image, time) in frameStream {
            let currentTime = CMTimeGetSeconds(time)
            await progressReporter?.update(currentTime: currentTime)
            let percentage = (currentTime / duration) * 100
            await delegate?.didUpdateProgress(current: currentTime, total: duration, percentage: percentage)

            // Recognize text
            print("\n🔎 Processing frame at \(String(format: "%.2f", currentTime))s (frame \(image.width)x\(image.height))")
            fflush(stdout)
            
            let recognizedText = try await textRecognizer.recognizeTextLines(in: image)
            let text = recognizedText?.trimmingCharacters(in: .whitespacesAndNewlines)

            // Check if text exists and is not empty
            if let text = text, !text.isEmpty {
                print("✅ TEXT FOUND: \"\(text.prefix(60))\"")
                fflush(stdout)
                // Check if this is the same as current subtitle or new
                if let pending = currentSubtitle {
                    // Use SmartTextFilter's improved similarity checking
                    let isSame = await smartFilter.isSameSubtitle(
                        pending.text, 
                        text, 
                        threshold: filterConfig.textSimilarityThreshold
                    )

                    if skipDuplicates && isSame {
                        // Same text - extend the duration by updating last seen time
                        print("⏱️  EXTENDING subtitle \(pending.index): duration now \(String(format: "%.2f", currentTime - CMTimeGetSeconds(pending.startTime)))s")
                        fflush(stdout)
                        currentSubtitle?.lastSeenTime = time
                    } else {
                        // Different text - finalize previous subtitle (with duration check)
                        let duration = CMTimeGetSeconds(pending.lastSeenTime) - CMTimeGetSeconds(pending.startTime)
                        
                        // Only save subtitle if it meets minimum duration requirement
                        if duration >= filterConfig.minimumSubtitleDuration {
                            let finalizedEntry = SubtitleEntry(
                                index: pending.index,
                                startTime: pending.startTime,
                                endTime: pending.lastSeenTime,
                                text: pending.text
                            )
                            print("💾 SAVED subtitle \(pending.index): \(String(format: "%.2f", CMTimeGetSeconds(pending.startTime)))s → \(String(format: "%.2f", CMTimeGetSeconds(pending.lastSeenTime)))s (duration: \(String(format: "%.2f", duration))s)")
                            print("   Text: \"\(pending.text.prefix(60))\"")
                            fflush(stdout)
                            
                            subtitleEntries.append(finalizedEntry)
                            await delegate?.didExtractSubtitle(finalizedEntry)
                            await opLogger.logSubtitleExtracted(
                                index: pending.index,
                                text: pending.text,
                                startTime: CMTimeGetSeconds(pending.startTime),
                                endTime: CMTimeGetSeconds(pending.lastSeenTime)
                            )
                        } else {
                            print("⏭️  SKIPPED subtitle \(pending.index): too short (\(String(format: "%.2f", duration))s < \(filterConfig.minimumSubtitleDuration)s)")
                            fflush(stdout)
                        }

                        // Start new subtitle
                        print("🆕 NEW subtitle \(index) starting at \(String(format: "%.2f", currentTime))s")
                        fflush(stdout)
                        currentSubtitle = PendingSubtitle(
                            index: index,
                            text: text,
                            startTime: time,
                            lastSeenTime: time
                        )
                        index += 1
                    }
                } else {
                    // First subtitle
                    print("🆕 FIRST subtitle \(index) starting at \(String(format: "%.2f", currentTime))s")
                    fflush(stdout)
                    currentSubtitle = PendingSubtitle(
                        index: index,
                        text: text,
                        startTime: time,
                        lastSeenTime: time
                    )
                    index += 1
                }
            } else {
                // No text detected - finalize current subtitle if exists (with duration check)
                if let pending = currentSubtitle {
                    let duration = CMTimeGetSeconds(pending.lastSeenTime) - CMTimeGetSeconds(pending.startTime)
                    
                    if duration >= filterConfig.minimumSubtitleDuration {
                        let finalizedEntry = SubtitleEntry(
                            index: pending.index,
                            startTime: pending.startTime,
                            endTime: pending.lastSeenTime,
                            text: pending.text
                        )
                        print("💾 SAVED subtitle \(pending.index): \(String(format: "%.2f", CMTimeGetSeconds(pending.startTime)))s → \(String(format: "%.2f", CMTimeGetSeconds(pending.lastSeenTime)))s (duration: \(String(format: "%.2f", duration))s)")
                        print("   Text: \"\(pending.text.prefix(60))\"")
                        fflush(stdout)
                        
                        subtitleEntries.append(finalizedEntry)
                        await delegate?.didExtractSubtitle(finalizedEntry)
                        await opLogger.logSubtitleExtracted(
                            index: pending.index,
                            text: pending.text,
                            startTime: CMTimeGetSeconds(pending.startTime),
                            endTime: CMTimeGetSeconds(pending.lastSeenTime)
                        )
                    } else {
                        print("⏭️  SKIPPED subtitle \(pending.index): too short (\(String(format: "%.2f", duration))s < \(filterConfig.minimumSubtitleDuration)s)")
                        fflush(stdout)
                    }
                    currentSubtitle = nil
                }
            }
        }

        // Finalize any remaining subtitle (with duration check)
        if let pending = currentSubtitle {
            let duration = CMTimeGetSeconds(pending.lastSeenTime) - CMTimeGetSeconds(pending.startTime)
            
            if duration >= filterConfig.minimumSubtitleDuration {
                let finalizedEntry = SubtitleEntry(
                    index: pending.index,
                    startTime: pending.startTime,
                    endTime: pending.lastSeenTime,
                    text: pending.text
                )
                print("💾 FINAL subtitle \(pending.index): \(String(format: "%.2f", CMTimeGetSeconds(pending.startTime)))s → \(String(format: "%.2f", CMTimeGetSeconds(pending.lastSeenTime)))s (duration: \(String(format: "%.2f", duration))s)")
                print("   Text: \"\(pending.text.prefix(60))\"")
                fflush(stdout)
                
                subtitleEntries.append(finalizedEntry)
                await delegate?.didExtractSubtitle(finalizedEntry)
                await opLogger.logSubtitleExtracted(
                    index: pending.index,
                    text: pending.text,
                    startTime: CMTimeGetSeconds(pending.startTime),
                    endTime: CMTimeGetSeconds(pending.lastSeenTime)
                )
            } else {
                print("⏭️  SKIPPED final subtitle \(pending.index): too short (\(String(format: "%.2f", duration))s < \(filterConfig.minimumSubtitleDuration)s)")
                fflush(stdout)
            }
        }

        await opLogger.logExtractionComplete()
        await progressReporter?.finish()
        await delegate?.didComplete(subtitles: subtitleEntries)
        
        // Log summary
        print("\n" + String(repeating: "=", count: 60))
        print("📊 EXTRACTION SUMMARY")
        print(String(repeating: "=", count: 60))
        print("✅ Total subtitles extracted: \(subtitleEntries.count)")
        print("⏱️  Minimum duration filter: \(filterConfig.minimumSubtitleDuration)s")
        print("🎯 Text similarity threshold: \(Int(filterConfig.textSimilarityThreshold * 100))%")
        print(String(repeating: "=", count: 60) + "\n")
        fflush(stdout)

        // Generate SRT file if output URL provided
        if let outputURL = outputURL {
            try srtGenerator.generate(from: subtitleEntries, outputURL: outputURL)
        }

        return subtitleEntries
    }

    /// Helper struct to track a subtitle that's currently being processed
    private struct PendingSubtitle {
        let index: Int
        let text: String
        let startTime: CMTime
        var lastSeenTime: CMTime
    }

    private func calculateSimilarity(_ s1: String, _ s2: String) -> Double {
        // Simple similarity check - can be enhanced with Levenshtein if needed
        if s1 == s2 { return 1.0 }

        // Use a basic approach: check if strings are very similar
        let set1 = Set(s1.lowercased())
        let set2 = Set(s2.lowercased())
        let intersection = set1.intersection(set2)
        let union = set1.union(set2)

        guard !union.isEmpty else { return 0.0 }
        return Double(intersection.count) / Double(union.count)
    }
}
