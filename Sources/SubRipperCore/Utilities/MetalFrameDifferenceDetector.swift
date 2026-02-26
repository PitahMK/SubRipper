import Metal
import MetalKit
import CoreGraphics
import CoreImage

/// GPU-accelerated frame difference detector using Metal
public class MetalFrameDifferenceDetector {

    public struct DifferenceResult {
        public let differencePercentage: Double
        public let hasSignificantChange: Bool

        public init(differencePercentage: Double, hasSignificantChange: Bool) {
            self.differencePercentage = differencePercentage
            self.hasSignificantChange = hasSignificantChange
        }
    }

    public struct Configuration {
        /// Threshold for detecting significant change (0.0 to 1.0)
        public let changeThreshold: Double

        /// Focus on subtitle region only (bottom portion of frame)
        public let focusSubtitleRegion: Bool

        /// Minimum time between frames (in seconds)
        public let maximumSkipDuration: TimeInterval

        /// Downscale factor for faster comparison
        public let downscaleFactor: Int

        /// Luminance difference threshold (0.0 to 1.0)
        public let luminanceThreshold: Float

        public init(
            changeThreshold: Double = 0.012,  // OPTIMIZED: 1.2% to catch 2.8% subtitle changes
            focusSubtitleRegion: Bool = true,
            maximumSkipDuration: TimeInterval = 2.0,
            downscaleFactor: Int = 4,
            luminanceThreshold: Float = 0.08  // OPTIMIZED: Lower for subtitle sensitivity
        ) {
            self.changeThreshold = changeThreshold
            self.focusSubtitleRegion = focusSubtitleRegion
            self.maximumSkipDuration = maximumSkipDuration
            self.downscaleFactor = downscaleFactor
            self.luminanceThreshold = luminanceThreshold
        }

        public static var `default`: Configuration {
            Configuration()
        }

        public static var sensitive: Configuration {
            Configuration(changeThreshold: 0.008, maximumSkipDuration: 1.5, luminanceThreshold: 0.06)  // 0.8%
        }

        public static var balanced: Configuration {
            Configuration(changeThreshold: 0.012, maximumSkipDuration: 2.0, luminanceThreshold: 0.08)  // 1.2%
        }

        public static var aggressive: Configuration {
            Configuration(changeThreshold: 0.020, maximumSkipDuration: 3.0, luminanceThreshold: 0.12)  // 2.0%
        }
    }

    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLComputePipelineState
    private let downsamplePipeline: MTLComputePipelineState
    private let extractRegionPipeline: MTLComputePipelineState
    private let config: Configuration
    private let textureLoader: MTKTextureLoader
    private let ciContext: CIContext

    private var previousTexture: MTLTexture?
    private var differenceBuffer: MTLBuffer?
    private weak var logger: OperationalLogger?
    
    public var deviceName: String {
        return device.name
    }

    public init(config: Configuration = .default, logger: OperationalLogger? = nil) throws {
        self.config = config
        self.logger = logger

        // Get Metal device
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw NSError(domain: "MetalFrameDifferenceDetector", code: -1,
                         userInfo: [NSLocalizedDescriptionKey: "Metal is not supported on this device"])
        }
        self.device = device

        // Create command queue
        guard let commandQueue = device.makeCommandQueue() else {
            throw NSError(domain: "MetalFrameDifferenceDetector", code: -2,
                         userInfo: [NSLocalizedDescriptionKey: "Failed to create Metal command queue"])
        }
        self.commandQueue = commandQueue

        // Load Metal library and create compute pipelines
        // First try to load from bundle, then try to compile from source
        let library: MTLLibrary
        if let bundleLibrary = try? device.makeDefaultLibrary(bundle: Bundle.module) {
            library = bundleLibrary
        } else if let sourceURL = Bundle.module.url(forResource: "FrameDifference", withExtension: "metal"),
                  let source = try? String(contentsOf: sourceURL) {
            library = try device.makeLibrary(source: source, options: nil)
        } else {
            throw NSError(domain: "MetalFrameDifferenceDetector", code: -3,
                         userInfo: [NSLocalizedDescriptionKey: "Failed to load or compile Metal library"])
        }

        guard let frameDiffFunction = library.makeFunction(name: "frameDifference") else {
            throw NSError(domain: "MetalFrameDifferenceDetector", code: -4,
                         userInfo: [NSLocalizedDescriptionKey: "Failed to load frameDifference function"])
        }

        guard let downsampleFunction = library.makeFunction(name: "downsampleImage") else {
            throw NSError(domain: "MetalFrameDifferenceDetector", code: -5,
                         userInfo: [NSLocalizedDescriptionKey: "Failed to load downsampleImage function"])
        }

        guard let extractRegionFunction = library.makeFunction(name: "extractSubtitleRegion") else {
            throw NSError(domain: "MetalFrameDifferenceDetector", code: -6,
                         userInfo: [NSLocalizedDescriptionKey: "Failed to load extractSubtitleRegion function"])
        }

        self.pipelineState = try device.makeComputePipelineState(function: frameDiffFunction)
        self.downsamplePipeline = try device.makeComputePipelineState(function: downsampleFunction)
        self.extractRegionPipeline = try device.makeComputePipelineState(function: extractRegionFunction)

        self.textureLoader = MTKTextureLoader(device: device)
        self.ciContext = CIContext(mtlDevice: device)

        // Silent initialization - logging handled by OperationalLogger
    }

    /// Detect change between frames using GPU acceleration
    public func detectChange(currentFrame: CGImage, currentTime: TimeInterval = 0) -> DifferenceResult {
        guard let currentTexture = createTexture(from: currentFrame) else {
            return DifferenceResult(differencePercentage: 1.0, hasSignificantChange: true)
        }

        guard let previousTexture = previousTexture else {
            // First frame - store it and return change
            self.previousTexture = currentTexture
            return DifferenceResult(differencePercentage: 1.0, hasSignificantChange: true)
        }

        // Process textures based on configuration
        let prevProcessed = processTexture(previousTexture)
        let currProcessed = processTexture(currentTexture)

        // Calculate difference on GPU
        let (differencePercentage, changedPixels, totalPixels) = calculateDifferenceGPU(
            previous: prevProcessed,
            current: currProcessed
        )

        let hasChange = differencePercentage >= config.changeThreshold

        // Log the frame difference if logger is available
        Task {
            await logger?.logFrameDifference(
                time: currentTime,
                differencePercent: differencePercentage,
                threshold: config.changeThreshold,
                changedPixels: changedPixels,
                totalPixels: totalPixels,
                isSignificant: hasChange
            )
        }

        if hasChange {
            self.previousTexture = currentTexture
        }

        return DifferenceResult(
            differencePercentage: differencePercentage,
            hasSignificantChange: hasChange
        )
    }

    /// Process texture (downsample and/or extract region)
    private func processTexture(_ texture: MTLTexture) -> MTLTexture {
        var processed = texture

        // Extract subtitle region if enabled
        if config.focusSubtitleRegion {
            processed = extractSubtitleRegion(from: processed)
        }

        // Downsample if needed
        if config.downscaleFactor > 1 {
            processed = downsample(texture: processed, factor: config.downscaleFactor)
        }

        return processed
    }

    /// Extract subtitle region (bottom third) using GPU
    private func extractSubtitleRegion(from texture: MTLTexture) -> MTLTexture {
        let regionHeight = texture.height / 3

        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texture.pixelFormat,
            width: texture.width,
            height: regionHeight,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]

        guard let outputTexture = device.makeTexture(descriptor: descriptor),
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else {
            return texture
        }

        encoder.setComputePipelineState(extractRegionPipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setTexture(outputTexture, index: 1)

        let threadGroupSize = MTLSize(width: 16, height: 16, depth: 1)
        let threadGroups = MTLSize(
            width: (outputTexture.width + 15) / 16,
            height: (outputTexture.height + 15) / 16,
            depth: 1
        )

        encoder.dispatchThreadgroups(threadGroups, threadsPerThreadgroup: threadGroupSize)
        encoder.endEncoding()

        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return outputTexture
    }

    /// Downsample texture using GPU
    private func downsample(texture: MTLTexture, factor: Int) -> MTLTexture {
        let newWidth = texture.width / factor
        let newHeight = texture.height / factor

        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texture.pixelFormat,
            width: newWidth,
            height: newHeight,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]

        guard let outputTexture = device.makeTexture(descriptor: descriptor),
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else {
            return texture
        }

        encoder.setComputePipelineState(downsamplePipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setTexture(outputTexture, index: 1)

        let threadGroupSize = MTLSize(width: 16, height: 16, depth: 1)
        let threadGroups = MTLSize(
            width: (newWidth + 15) / 16,
            height: (newHeight + 15) / 16,
            depth: 1
        )

        encoder.dispatchThreadgroups(threadGroups, threadsPerThreadgroup: threadGroupSize)
        encoder.endEncoding()

        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return outputTexture
    }

    /// Calculate frame difference using GPU compute shader
    /// OPTIMIZED: Uses pixel sampling (every 4th pixel) for 16x speedup
    private func calculateDifferenceGPU(previous: MTLTexture, current: MTLTexture) -> (percentage: Double, changedPixels: Int, totalPixels: Int) {
        // OPTIMIZATION: We're sampling every 4th pixel, so divide dimensions by 4
        let sampledWidth = (previous.width + 3) / 4
        let sampledHeight = (previous.height + 3) / 4
        let sampledPixels = sampledWidth * sampledHeight

        // Create or reuse difference buffer
        if differenceBuffer == nil || differenceBuffer!.length < MemoryLayout<UInt32>.size {
            differenceBuffer = device.makeBuffer(length: MemoryLayout<UInt32>.size, options: .storageModeShared)
        }

        guard let buffer = differenceBuffer,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else {
            return (1.0, sampledPixels, sampledPixels)
        }

        // Reset buffer
        let bufferPointer = buffer.contents().bindMemory(to: UInt32.self, capacity: 1)
        bufferPointer.pointee = 0

        // Set up compute command
        encoder.setComputePipelineState(pipelineState)
        encoder.setTexture(previous, index: 0)
        encoder.setTexture(current, index: 1)
        encoder.setBuffer(buffer, offset: 0, index: 0)

        var threshold = config.luminanceThreshold
        encoder.setBytes(&threshold, length: MemoryLayout<Float>.size, index: 1)

        // Calculate thread groups for SAMPLED pixels (divide by 4)
        let threadGroupSize = MTLSize(width: 16, height: 16, depth: 1)
        let threadGroups = MTLSize(
            width: (sampledWidth + 15) / 16,
            height: (sampledHeight + 15) / 16,
            depth: 1
        )

        // Log shader execution details
        Task {
            await logger?.logMetalShaderExecution(
                shaderName: "frameDifference",
                inputSize: (previous.width, previous.height),
                outputSize: (current.width, current.height),
                threadGroups: (threadGroups.width, threadGroups.height),
                threadsPerGroup: (threadGroupSize.width, threadGroupSize.height)
            )
        }

        encoder.dispatchThreadgroups(threadGroups, threadsPerThreadgroup: threadGroupSize)
        encoder.endEncoding()

        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        // Read result
        let differenceCount = Int(bufferPointer.pointee)
        let percentage = Double(differenceCount) / Double(sampledPixels)

        return (percentage, differenceCount, sampledPixels)
    }

    /// Create Metal texture from CGImage
    private func createTexture(from image: CGImage) -> MTLTexture? {
        let ciImage = CIImage(cgImage: image)

        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: image.width,
            height: image.height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]

        guard let texture = device.makeTexture(descriptor: descriptor) else {
            return nil
        }

        ciContext.render(ciImage, to: texture, commandBuffer: nil, bounds: ciImage.extent, colorSpace: CGColorSpaceCreateDeviceRGB())

        return texture
    }

    /// Reset detector state
    public func reset() {
        previousTexture = nil
        differenceBuffer = nil
    }
}
