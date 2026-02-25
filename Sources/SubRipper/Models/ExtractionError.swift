import Foundation

enum ExtractionError: LocalizedError {
    case videoNotReadable
    case invalidVideoDuration
    case noTextDetected
    case frameExtractionFailed(reason: String)
    case textRecognitionFailed(reason: String)
    case fileWriteFailed(reason: String)

    var errorDescription: String? {
        switch self {
        case .videoNotReadable:
            return "The video file cannot be read. Please check the file format and permissions."
        case .invalidVideoDuration:
            return "The video has an invalid duration. The file may be corrupted."
        case .noTextDetected:
            return "No text was detected in any video frames."
        case .frameExtractionFailed(let reason):
            return "Failed to extract frames from video: \(reason)"
        case .textRecognitionFailed(let reason):
            return "Failed to recognize text: \(reason)"
        case .fileWriteFailed(let reason):
            return "Failed to write output file: \(reason)"
        }
    }
}
