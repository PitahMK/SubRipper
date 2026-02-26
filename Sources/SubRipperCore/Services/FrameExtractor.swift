import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo

public actor FrameExtractor {
    private let asset: AVAsset
    private let imageGenerator: AVAssetImageGenerator

    public enum ExtractionStrategy {
        case fixedInterval(TimeInterval)
        case adaptive(FrameDifferenceDetector.Configuration)
    }

    public init(videoURL: URL) async throws {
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

        // OPTIMIZATION: Request smaller frames directly from decoder (massive speedup!)
        // Instead of extracting 4K and downsampling, ask for 640px width directly
        // This reduces memory bandwidth by 90%+ and speeds up texture creation
        imageGenerator.maximumSize = CGSize(width: 640, height: 360)
    }

    /// Extract frames using the specified strategy
    public func extractFrames(strategy: ExtractionStrategy = .fixedInterval(0.5), logger: OperationalLogger? = nil) async throws -> AsyncStream<(CGImage, CMTime)> {
        switch strategy {
        case .fixedInterval(let interval):
            return try await extractFramesFixedInterval(interval: interval)
        case .adaptive(let config):
            return try await extractFramesAdaptive(config: config, logger: logger)
        }
    }

    /// Legacy method for backward compatibility
    public func extractFrames(interval: TimeInterval) async throws -> AsyncStream<(CGImage, CMTime)> {
        return try await extractFramesFixedInterval(interval: interval)
    }

    /// Extract frames at fixed intervals
    private func extractFramesFixedInterval(interval: TimeInterval) async throws -> AsyncStream<(CGImage, CMTime)> {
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

    /// Extract frames adaptively based on frame differences (GPU-accelerated with Metal)
    private func extractFramesAdaptive(config: FrameDifferenceDetector.Configuration, logger: OperationalLogger? = nil) async throws -> AsyncStream<(CGImage, CMTime)> {
        let duration = try await asset.load(.duration)
        let durationSeconds = CMTimeGetSeconds(duration)

        guard durationSeconds.isFinite && durationSeconds > 0 else {
            throw ExtractionError.invalidVideoDuration
        }

        return AsyncStream { continuation in
            Task {
                // Try to use Metal-accelerated detector, fall back to CPU if unavailable
                let useMetalDetector: Bool
                let metalDetector: MetalFrameDifferenceDetector?
                var cpuDetector: FrameDifferenceDetector?

                do {
                    let metalConfig = MetalFrameDifferenceDetector.Configuration(
                        changeThreshold: config.changeThreshold,
                        focusSubtitleRegion: config.focusSubtitleRegion,
                        maximumSkipDuration: config.maximumSkipDuration,
                        downscaleFactor: config.downscaleFactor
                    )
                    let detector = try MetalFrameDifferenceDetector(config: metalConfig, logger: logger)
                    metalDetector = detector
                    useMetalDetector = true
                    await logger?.logMetalInitialized(deviceName: detector.deviceName)
                } catch {
                    metalDetector = nil
                    cpuDetector = FrameDifferenceDetector(config: config)
                    useMetalDetector = false
                    await logger?.logMetalFallback(reason: error.localizedDescription)
                }

                var currentTime: TimeInterval = 0
                var lastExtractedTime: TimeInterval = -config.maximumSkipDuration
                // OPTIMIZATION: Sample every 300ms instead of 100ms (3x faster, still catches subtitle changes)
                // Subtitles don't change 10 times per second, so this is more than sufficient
                let sampleInterval: TimeInterval = 0.3

                while currentTime < durationSeconds {
                    let cmTime = CMTime(seconds: currentTime, preferredTimescale: 600)

                    do {
                        let cgImage = try imageGenerator.copyCGImage(at: cmTime, actualTime: nil)

                        // Check if this frame is significantly different using Metal or CPU
                        let result: (differencePercentage: Double, hasSignificantChange: Bool)

                        if useMetalDetector, let detector = metalDetector {
                            let metalResult = detector.detectChange(currentFrame: cgImage, currentTime: currentTime)
                            result = (metalResult.differencePercentage, metalResult.hasSignificantChange)
                        } else if var detector = cpuDetector {
                            let cpuResult = detector.detectChange(currentFrame: cgImage)
                            result = (cpuResult.differencePercentage, cpuResult.hasSignificantChange)
                            cpuDetector = detector
                        } else {
                            result = (1.0, true)
                        }

                        let timeSinceLastExtraction = currentTime - lastExtractedTime
                        let shouldExtract = result.hasSignificantChange ||
                                          timeSinceLastExtraction >= config.maximumSkipDuration

                        if shouldExtract {
                            await logger?.logFrameProcessed()
                            continuation.yield((cgImage, cmTime))
                            lastExtractedTime = currentTime
                        } else {
                            await logger?.logFrameSkipped()
                        }

                        // Update progress
                        await logger?.updateProgress(currentTime: currentTime)
                    } catch {
                        print("⚠️  Warning: Failed to extract frame at \(currentTime)s: \(error)")
                        fflush(stdout)
                    }

                    currentTime += sampleInterval
                }

                continuation.finish()
            }
        }
    }

    public func getDuration() async throws -> TimeInterval {
        let duration = try await asset.load(.duration)
        return CMTimeGetSeconds(duration)
    }
}
