import ArgumentParser
import Foundation

@available(macOS 10.15, macCatalyst 13, iOS 13, tvOS 13, watchOS 6, *)
struct ExtractCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "extract",
        abstract: "Extract subtitles from a video file"
    )

    @Argument(
        help: "Path to the input video file",
        completion: .file(extensions: ["mp4", "mov", "m4v", "avi"])
    )
    var inputVideo: String

    @Argument(
        help: "Path to the output SRT file"
    )
    var outputSRT: String

    @Option(
        name: .shortAndLong,
        help: "Frame extraction interval in seconds (default: 0.5)"
    )
    var interval: Double = 0.5

    @Option(
        name: .shortAndLong,
        help: "Recognition languages in priority order (comma-separated, e.g., 'en,es,fr')"
    )
    var languages: String = "en"

    @Flag(
        name: .shortAndLong,
        help: "Show detailed progress information"
    )
    var verbose: Bool = false

    @Flag(
        name: .long,
        help: "Skip duplicate text from consecutive frames"
    )
    var skipDuplicates: Bool = true

    func validate() throws {
        // Validate input file exists
        guard FileManager.default.fileExists(atPath: inputVideo) else {
            throw ValidationError("Input video file does not exist: \(inputVideo)")
        }

        // Validate interval is positive
        guard interval > 0 else {
            throw ValidationError("Interval must be greater than 0")
        }

        // Validate output path is writable
        let outputURL = URL(fileURLWithPath: outputSRT)
        let outputDirectory = outputURL.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: outputDirectory.path) else {
            throw ValidationError("Output directory is not writable: \(outputDirectory.path)")
        }
    }

    mutating func run() async throws {
        let inputURL = URL(fileURLWithPath: inputVideo)
        let outputURL = URL(fileURLWithPath: outputSRT)
        let languageCodes = languages.split(separator: ",").map(String.init)

        let progressReporter = ProgressReporter(verbose: verbose)

        let processor = SubtitleProcessor(
            frameInterval: interval,
            languages: languageCodes,
            skipDuplicates: skipDuplicates,
            progressReporter: progressReporter
        )

        do {
            try await processor.process(inputURL: inputURL, outputURL: outputURL)
            print("✓ Subtitles successfully extracted to: \(outputSRT)")
        } catch let error as ExtractionError {
            print("Error: \(error.localizedDescription)")
            throw ExitCode.failure
        }
    }
}
