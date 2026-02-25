import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo

actor FrameExtractor {
    private let asset: AVAsset
    private let imageGenerator: AVAssetImageGenerator

    init(videoURL: URL) async throws {
        self.asset = AVAsset(url: videoURL)

        // Verify asset is readable
        guard try await asset.load(.isReadable) else {
            throw ExtractionError.videoNotReadable
        }

        self.imageGenerator = AVAssetImageGenerator(asset: asset)

        // Configure for precise frame extraction
        imageGenerator.requestedTimeToleranceBefore = .zero
        imageGenerator.requestedTimeToleranceAfter = .zero
        imageGenerator.appliesPreferredTrackTransform = true // Handle rotation
    }

    func extractFrames(interval: TimeInterval) async throws -> AsyncStream<(CGImage, CMTime)> {
        let duration = try await asset.load(.duration)
        let durationSeconds = CMTimeGetSeconds(duration)

        guard durationSeconds.isFinite && durationSeconds > 0 else {
            throw ExtractionError.invalidVideoDuration
        }

        return AsyncStream { continuation in
            Task {
                var currentTime: TimeInterval = 0

                while currentTime < durationSeconds {
                    let cmTime = CMTime(seconds: currentTime, preferredTimescale: 600)

                    do {
                        let cgImage = try imageGenerator.copyCGImage(at: cmTime, actualTime: nil)
                        continuation.yield((cgImage, cmTime))
                    } catch {
                        // Log but continue processing other frames
                        print("Warning: Failed to extract frame at \(currentTime)s: \(error)")
                    }

                    currentTime += interval
                }

                continuation.finish()
            }
        }
    }

    func getDuration() async throws -> TimeInterval {
        let duration = try await asset.load(.duration)
        return CMTimeGetSeconds(duration)
    }
}
