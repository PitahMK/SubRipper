import Foundation
import CoreMedia
import CoreGraphics

actor SubtitleProcessor {
    private let frameInterval: TimeInterval
    private let languages: [String]
    private let skipDuplicates: Bool
    private let progressReporter: ProgressReporter

    init(
        frameInterval: TimeInterval,
        languages: [String],
        skipDuplicates: Bool,
        progressReporter: ProgressReporter
    ) {
        self.frameInterval = frameInterval
        self.languages = languages
        self.skipDuplicates = skipDuplicates
        self.progressReporter = progressReporter
    }

    func process(inputURL: URL, outputURL: URL) async throws {
        // Initialize services
        let frameExtractor = try await FrameExtractor(videoURL: inputURL)
        let textRecognizer = TextRecognizer(languages: languages)
        let srtGenerator = SRTGenerator()

        // Get video duration for progress reporting
        let duration = try await frameExtractor.getDuration()
        await progressReporter.start(totalDuration: duration)

        // Process frames
        var subtitleEntries: [SubtitleEntry] = []
        var index = 1
        var previousText: String?

        let frameStream = try await frameExtractor.extractFrames(interval: frameInterval)

        for await (image, time) in frameStream {
            await progressReporter.update(currentTime: CMTimeGetSeconds(time))

            // Recognize text
            guard let text = try await textRecognizer.recognizeTextLines(in: image),
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                continue
            }

            // Skip duplicates if enabled
            if skipDuplicates, let prevText = previousText {
                let similarity = calculateSimilarity(prevText, text)
                if similarity > 0.9 {
                    // Extend previous subtitle end time
                    if !subtitleEntries.isEmpty {
                        let lastEntry = subtitleEntries.removeLast()
                        let endTime = CMTimeAdd(time, CMTime(seconds: frameInterval, preferredTimescale: 600))
                        let updatedEntry = SubtitleEntry(
                            index: lastEntry.index,
                            startTime: lastEntry.startTime,
                            endTime: endTime,
                            text: lastEntry.text
                        )
                        subtitleEntries.append(updatedEntry)
                    }
                    previousText = text
                    continue
                }
            }

            // Create subtitle entry
            let startTime = time
            let endTime = CMTimeAdd(time, CMTime(seconds: frameInterval, preferredTimescale: 600))

            let entry = SubtitleEntry(
                index: index,
                startTime: startTime,
                endTime: endTime,
                text: text
            )

            subtitleEntries.append(entry)
            previousText = text
            index += 1
        }

        await progressReporter.finish()

        // Generate SRT file
        try srtGenerator.generate(from: subtitleEntries, outputURL: outputURL)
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
