import Foundation

public struct SRTGenerator {
    public init() {}

    public func generate(from entries: [SubtitleEntry], outputURL: URL) throws {
        guard !entries.isEmpty else {
            throw ExtractionError.noTextDetected
        }

        // Generate SRT content
        let srtContent = entries
            .map { $0.toSRTFormat() }
            .joined(separator: "\n")

        // Write to file with UTF-8 encoding
        do {
            try srtContent.write(to: outputURL, atomically: true, encoding: .utf8)
        } catch {
            throw ExtractionError.fileWriteFailed(reason: error.localizedDescription)
        }
    }

    func generateString(from entries: [SubtitleEntry]) -> String {
        entries
            .map { $0.toSRTFormat() }
            .joined(separator: "\n")
    }
}
