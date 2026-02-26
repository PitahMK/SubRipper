import CoreGraphics
import Accelerate

/// Detects significant differences between consecutive frames for adaptive extraction
public struct FrameDifferenceDetector {

    public struct DifferenceResult {
        public let differencePercentage: Double
        public let hasSignificantChange: Bool
        public let changedRegions: [CGRect]

        public init(differencePercentage: Double, hasSignificantChange: Bool, changedRegions: [CGRect] = []) {
            self.differencePercentage = differencePercentage
            self.hasSignificantChange = hasSignificantChange
            self.changedRegions = changedRegions
        }
    }

    public struct Configuration {
        /// Threshold for detecting significant change (0.0 to 1.0)
        /// Default: 0.05 means 5% of pixels must change
        public let changeThreshold: Double

        /// Focus on subtitle region only (bottom portion of frame)
        public let focusSubtitleRegion: Bool

        /// Minimum time between frames (in seconds) even if no change
        /// This ensures we don't miss very slow fades or transitions
        public let maximumSkipDuration: TimeInterval

        /// Downscale factor for faster comparison (1 = full size, 2 = half size, 4 = quarter size)
        public let downscaleFactor: Int

        public init(
            changeThreshold: Double = 0.012,  // OPTIMIZED: 1.2% to catch 2.8% subtitle changes
            focusSubtitleRegion: Bool = true,
            maximumSkipDuration: TimeInterval = 2.0,
            downscaleFactor: Int = 4
        ) {
            self.changeThreshold = changeThreshold
            self.focusSubtitleRegion = focusSubtitleRegion
            self.maximumSkipDuration = maximumSkipDuration
            self.downscaleFactor = downscaleFactor
        }

        public static var `default`: Configuration {
            Configuration()
        }

        public static var sensitive: Configuration {
            Configuration(changeThreshold: 0.008, maximumSkipDuration: 1.5)  // 0.8%
        }

        public static var balanced: Configuration {
            Configuration(changeThreshold: 0.012, maximumSkipDuration: 2.0)  // 1.2%
        }

        public static var aggressive: Configuration {
            Configuration(changeThreshold: 0.020, maximumSkipDuration: 3.0)  // 2.0%
        }
    }

    private let config: Configuration
    private var previousFrame: CGImage?
    private var previousFrameData: [UInt8]?

    public init(config: Configuration = .default) {
        self.config = config
    }

    /// Compare two frames and determine if there's a significant change
    public mutating func detectChange(currentFrame: CGImage) -> DifferenceResult {
        guard let previousFrame = previousFrame,
              let previousData = previousFrameData else {
            // First frame - always process it
            storeFrame(currentFrame)
            return DifferenceResult(differencePercentage: 1.0, hasSignificantChange: true)
        }

        // Fast path: if dimensions changed, definitely a change
        if currentFrame.width != previousFrame.width || currentFrame.height != previousFrame.height {
            storeFrame(currentFrame)
            return DifferenceResult(differencePercentage: 1.0, hasSignificantChange: true)
        }

        // Get current frame data
        guard let currentData = extractPixelData(from: currentFrame) else {
            storeFrame(currentFrame)
            return DifferenceResult(differencePercentage: 0.5, hasSignificantChange: true)
        }

        // Calculate difference
        let difference = calculateDifference(previous: previousData, current: currentData, width: currentFrame.width, height: currentFrame.height)

        let hasChange = difference >= config.changeThreshold

        if hasChange {
            storeFrame(currentFrame)
        }

        return DifferenceResult(
            differencePercentage: difference,
            hasSignificantChange: hasChange
        )
    }

    /// Store the current frame for next comparison
    private mutating func storeFrame(_ frame: CGImage) {
        self.previousFrame = frame
        self.previousFrameData = extractPixelData(from: frame)
    }

    /// Reset the detector (useful when starting a new video)
    public mutating func reset() {
        previousFrame = nil
        previousFrameData = nil
    }

    /// Extract pixel data from image for comparison
    private func extractPixelData(from image: CGImage) -> [UInt8]? {
        let width = image.width / config.downscaleFactor
        let height = image.height / config.downscaleFactor

        // Focus on subtitle region if enabled (bottom 1/3 of frame)
        let regionHeight = config.focusSubtitleRegion ? height / 3 : height
        let regionY = config.focusSubtitleRegion ? (height * 2) / 3 : 0

        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        let totalBytes = regionHeight * bytesPerRow

        var pixelData = [UInt8](repeating: 0, count: totalBytes)

        guard let context = CGContext(
            data: &pixelData,
            width: width,
            height: regionHeight,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        // Draw the relevant region
        let sourceRect = CGRect(
            x: 0,
            y: CGFloat(regionY),
            width: CGFloat(image.width),
            height: CGFloat(image.height - regionY)
        )

        let destRect = CGRect(x: 0, y: 0, width: width, height: regionHeight)

        context.interpolationQuality = .low

        if let croppedImage = image.cropping(to: sourceRect) {
            context.draw(croppedImage, in: destRect)
        } else {
            context.draw(image, in: destRect)
        }

        return pixelData
    }

    /// Calculate the difference between two pixel arrays
    private func calculateDifference(previous: [UInt8], current: [UInt8], width: Int, height: Int) -> Double {
        guard previous.count == current.count else {
            return 1.0
        }

        let regionHeight = config.focusSubtitleRegion ? height / 3 : height
        let totalPixels = width * regionHeight

        // Fast difference calculation using SIMD/Accelerate if available
        // For simplicity, we'll use a threshold-based approach
        var differentPixels = 0
        let threshold: UInt8 = 30 // Pixel difference threshold

        // Compare every 4th byte (RGBA), focusing on luminance
        // We'll sample every pixel for better accuracy
        let pixelStride = 4 // RGBA

        for i in Swift.stride(from: 0, to: previous.count, by: pixelStride) {
            guard i + 2 < previous.count else { break }

            // Calculate luminance difference (weighted RGB)
            let prevLum = Int(previous[i]) * 299 + Int(previous[i+1]) * 587 + Int(previous[i+2]) * 114
            let currLum = Int(current[i]) * 299 + Int(current[i+1]) * 587 + Int(current[i+2]) * 114

            let diff = abs(prevLum - currLum) / 1000 // Normalize to 0-255 range

            if diff > Int(threshold) {
                differentPixels += 1
            }
        }

        return Double(differentPixels) / Double(totalPixels)
    }
}
