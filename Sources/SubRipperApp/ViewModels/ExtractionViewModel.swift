import SwiftUI
import SubRipperCore
import AVFoundation
import UniformTypeIdentifiers

enum ExtractionMode: String, CaseIterable {
    case fixedInterval = "Fixed Interval"
    case adaptive = "Adaptive (Recommended)"

    var description: String {
        switch self {
        case .fixedInterval:
            return "Extract frames at regular intervals"
        case .adaptive:
            return "Intelligently extract only when content changes"
        }
    }
}

enum AdaptiveSensitivity: String, CaseIterable {
    case sensitive = "Sensitive (0.8%)"
    case balanced = "Balanced (1.2%)"
    case aggressive = "Aggressive (2.0%)"

    var config: FrameDifferenceDetector.Configuration {
        switch self {
        case .sensitive:
            return .sensitive
        case .balanced:
            return .balanced
        case .aggressive:
            return .aggressive
        }
    }
}

enum SmartFilterMode: String, CaseIterable {
    case off = "Off"
    case permissive = "Permissive"
    case balanced = "Balanced"
    case aggressive = "Aggressive"

    var filterConfig: SmartTextFilter.FilterConfiguration {
        switch self {
        case .off:
            return SmartTextFilter.FilterConfiguration(
                filterStaticText: false,
                filterByPosition: false,
                filterBySize: false,
                useImageClassification: false
            )
        case .permissive:
            return .permissive
        case .balanced:
            return .default
        case .aggressive:
            return .aggressive
        }
    }
}

@MainActor
@Observable
class ExtractionViewModel {
    // Video state
    var videoURL: URL?
    var videoThumbnail: NSImage?
    var videoDuration: String = ""

    // Processing state
    var isProcessing: Bool = false
    var progress: Double = 0.0
    var currentTime: String = "00:00"
    var totalTime: String = "00:00"
    var extractedSubtitles: [SubtitleEntry] = []
    var errorMessage: String?

    // Settings
    var extractionMode: ExtractionMode = .adaptive  // Always use adaptive mode - intelligently extract only when content changes
    var frameInterval: Double = 0.2  // Not used in adaptive mode (kept for backward compatibility)
    var adaptiveSensitivity: AdaptiveSensitivity = .balanced  // Balanced sensitivity (1.2%) - detects all meaningful changes
    var selectedLanguage: String = ""  // Empty string = automatic language detection
    var skipDuplicates: Bool = true  // Enabled by default - merges consecutive frames with identical text

    // Smart filtering settings
    var smartFilterMode: SmartFilterMode = .off  // Off by default for music videos - capture all text
    var filterLogos: Bool = false  // Don't filter logos automatically
    var filterByPosition: Bool = false  // Accept text anywhere on screen

    // Task management
    private var processingTask: Task<Void, Never>?

    // Language options (using full locale codes for better accent recognition)
    let availableLanguages = [
        ("fr-FR", "French"),
        ("en-US", "English (US)"),
        ("en-GB", "English (UK)"),
        ("es-ES", "Spanish (Spain)"),
        ("es-MX", "Spanish (Mexico)"),
        ("de-DE", "German"),
        ("it-IT", "Italian"),
        ("pt-PT", "Portuguese (Portugal)"),
        ("pt-BR", "Portuguese (Brazil)"),
        ("ja-JP", "Japanese"),
        ("zh-Hans", "Chinese (Simplified)"),
        ("zh-Hant", "Chinese (Traditional)"),
        ("ko-KR", "Korean"),
        ("ar-SA", "Arabic"),
        ("ru-RU", "Russian")
    ]

    func loadVideo(from url: URL) {
        videoURL = url
        errorMessage = nil
        extractedSubtitles.removeAll()

        // Generate thumbnail
        Task {
            videoThumbnail = await generateThumbnail(for: url)
            videoDuration = await getVideoDuration(for: url)
        }
    }

    func startExtraction() {
        guard let videoURL = videoURL else {
            errorMessage = "Please select a video file first"
            return
        }

        isProcessing = true
        errorMessage = nil
        extractedSubtitles.removeAll()
        progress = 0.0

        processingTask = Task {
            do {
                // Create filter configuration based on settings
                var filterConfig = smartFilterMode.filterConfig
                if !filterLogos {
                    // Preserve all settings but disable logo filtering
                    filterConfig = SmartTextFilter.FilterConfiguration(
                        subtitleRegion: filterConfig.subtitleRegion,
                        minimumTextHeight: filterConfig.minimumTextHeight,
                        maximumTextHeight: filterConfig.maximumTextHeight,
                        staticTextThreshold: filterConfig.staticTextThreshold,
                        positionTolerance: filterConfig.positionTolerance,
                        minimumConfidence: filterConfig.minimumConfidence,
                        filterStaticText: false,
                        filterByPosition: filterByPosition,
                        filterBySize: filterConfig.filterBySize,
                        useImageClassification: false
                    )
                } else if !filterByPosition {
                    // User disabled position filtering
                    filterConfig = SmartTextFilter.FilterConfiguration(
                        subtitleRegion: filterConfig.subtitleRegion,
                        minimumTextHeight: filterConfig.minimumTextHeight,
                        maximumTextHeight: filterConfig.maximumTextHeight,
                        staticTextThreshold: filterConfig.staticTextThreshold,
                        positionTolerance: filterConfig.positionTolerance,
                        minimumConfidence: filterConfig.minimumConfidence,
                        filterStaticText: filterConfig.filterStaticText,
                        filterByPosition: false,
                        filterBySize: filterConfig.filterBySize,
                        useImageClassification: filterConfig.useImageClassification
                    )
                }

                // Determine extraction strategy
                let strategy: FrameExtractor.ExtractionStrategy
                switch extractionMode {
                case .fixedInterval:
                    strategy = .fixedInterval(frameInterval)
                case .adaptive:
                    strategy = .adaptive(adaptiveSensitivity.config)
                }

                let processor = SubtitleProcessor(
                    extractionStrategy: strategy,
                    languages: [],  // Empty array = automatic language detection
                    skipDuplicates: skipDuplicates,
                    filterConfig: filterConfig,
                    delegate: self
                )

                _ = try await processor.process(inputURL: videoURL, outputURL: nil)

            } catch {
                errorMessage = error.localizedDescription
            }

            isProcessing = false
        }
    }

    func cancelExtraction() {
        processingTask?.cancel()
        processingTask = nil
        isProcessing = false
    }

    func exportSRT() {
        guard !extractedSubtitles.isEmpty else {
            errorMessage = "No subtitles to export"
            return
        }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [UTType(filenameExtension: "srt")!]
        savePanel.nameFieldStringValue = "subtitles.srt"
        savePanel.canCreateDirectories = true

        savePanel.begin { [weak self] response in
            guard let self = self, response == .OK, let url = savePanel.url else { return }

            do {
                let generator = SRTGenerator()
                try generator.generate(from: self.extractedSubtitles, outputURL: url)
            } catch {
                self.errorMessage = "Export failed: \(error.localizedDescription)"
            }
        }
    }

    // Helper methods
    private func generateThumbnail(for url: URL) async -> NSImage? {
        let asset = AVAsset(url: url)
        let imageGenerator = AVAssetImageGenerator(asset: asset)
        imageGenerator.appliesPreferredTrackTransform = true

        do {
            let cgImage = try imageGenerator.copyCGImage(at: .zero, actualTime: nil)
            return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        } catch {
            return nil
        }
    }

    private func getVideoDuration(for url: URL) async -> String {
        let asset = AVAsset(url: url)

        do {
            let duration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(duration)
            return formatTime(seconds)
        } catch {
            return "Unknown"
        }
    }

    func formatTime(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds / 60)
        let secs = Int(seconds.truncatingRemainder(dividingBy: 60))
        return String(format: "%02d:%02d", mins, secs)
    }
}

// MARK: - UIProgressDelegate
extension ExtractionViewModel: UIProgressDelegate {
    func didUpdateProgress(current: TimeInterval, total: TimeInterval, percentage: Double) {
        self.progress = percentage / 100.0
        self.currentTime = formatTime(current)
        self.totalTime = formatTime(total)
    }

    func didExtractSubtitle(_ entry: SubtitleEntry) {
        extractedSubtitles.append(entry)
    }

    func didComplete(subtitles: [SubtitleEntry]) {
        print("✅ Extraction complete! Total subtitles: \(subtitles.count)")
        print("📊 extractedSubtitles array has: \(extractedSubtitles.count) items")
        isProcessing = false  // Mark processing as complete
        // Final update - subtitles are already populated via didExtractSubtitle
    }

    func didEncounterError(_ error: Error) {
        errorMessage = error.localizedDescription
        isProcessing = false
    }
}
