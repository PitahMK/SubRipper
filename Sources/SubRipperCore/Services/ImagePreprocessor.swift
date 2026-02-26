import Foundation
import CoreImage
import CoreGraphics
import Metal
import MetalKit

/// Preprocesses images to improve OCR accuracy by removing noise, enhancing contrast, and binarizing text
public actor ImagePreprocessor {
    
    private let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLComputePipelineState?
    private let ciContext: CIContext
    
    public enum PreprocessingMode {
        case none           // No preprocessing
        case enhance        // Sharpen and enhance contrast
        case binarize       // Convert to pure black/white (best for subtitles)
        case aggressive     // Binarize + denoise + sharpen
    }
    
    private let mode: PreprocessingMode
    
    public init(mode: PreprocessingMode = .binarize) {
        self.mode = mode
        self.device = MTLCreateSystemDefaultDevice()
        self.commandQueue = device?.makeCommandQueue()
        
        // Try to create Metal pipeline for binarization
        if let device = device {
            self.ciContext = CIContext(mtlDevice: device)
            
            // Create compute pipeline for binarization
            let library = try? device.makeDefaultLibrary(bundle: .main)
            if let function = library?.makeFunction(name: "binarizeSubtitle") {
                self.pipelineState = try? device.makeComputePipelineState(function: function)
            } else {
                self.pipelineState = nil
            }
        } else {
            self.ciContext = CIContext()
            self.pipelineState = nil
        }
    }
    
    /// Preprocess an image to improve OCR accuracy
    public func preprocess(_ image: CGImage) -> CGImage {
        switch mode {
        case .none:
            return image
            
        case .enhance:
            return enhanceForOCR(image)
            
        case .binarize:
            // Try Metal binarization first, fall back to CoreImage
            if let binarized = binarizeWithMetal(image) {
                return binarized
            }
            return binarizeWithCoreImage(image)
            
        case .aggressive:
            let denoised = denoise(image)
            let enhanced = enhanceForOCR(denoised)
            if let binarized = binarizeWithMetal(enhanced) {
                return binarized
            }
            return binarizeWithCoreImage(enhanced)
        }
    }
    
    // MARK: - Metal Binarization (Fastest)
    
    private func binarizeWithMetal(_ image: CGImage) -> CGImage? {
        guard let device = device,
              let commandQueue = commandQueue,
              let pipelineState = pipelineState else {
            return nil
        }
        
        // Create Metal textures
        let textureLoader = MTKTextureLoader(device: device)
        
        guard let inputTexture = try? textureLoader.newTexture(cgImage: image, options: [
            .textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue),
            .SRGB: false
        ]) else {
            return nil
        }
        
        let textureDescriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: inputTexture.pixelFormat,
            width: inputTexture.width,
            height: inputTexture.height,
            mipmapped: false
        )
        textureDescriptor.usage = [.shaderWrite, .shaderRead]
        
        guard let outputTexture = device.makeTexture(descriptor: textureDescriptor) else {
            return nil
        }
        
        // Execute compute shader
        guard let commandBuffer = commandQueue.makeCommandBuffer(),
              let computeEncoder = commandBuffer.makeComputeCommandEncoder() else {
            return nil
        }
        
        computeEncoder.setComputePipelineState(pipelineState)
        computeEncoder.setTexture(inputTexture, index: 0)
        computeEncoder.setTexture(outputTexture, index: 1)
        
        let threadGroupSize = MTLSize(width: 16, height: 16, depth: 1)
        let threadGroups = MTLSize(
            width: (inputTexture.width + threadGroupSize.width - 1) / threadGroupSize.width,
            height: (inputTexture.height + threadGroupSize.height - 1) / threadGroupSize.height,
            depth: 1
        )
        
        computeEncoder.dispatchThreadgroups(threadGroups, threadsPerThreadgroup: threadGroupSize)
        computeEncoder.endEncoding()
        
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        
        // Convert texture back to CGImage
        return textureToImage(outputTexture)
    }
    
    private func textureToImage(_ texture: MTLTexture) -> CGImage? {
        let width = texture.width
        let height = texture.height
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        let totalBytes = height * bytesPerRow
        
        var imageBytes = [UInt8](repeating: 0, count: totalBytes)
        
        texture.getBytes(&imageBytes,
                        bytesPerRow: bytesPerRow,
                        from: MTLRegionMake2D(0, 0, width, height),
                        mipmapLevel: 0)
        
        guard let dataProvider = CGDataProvider(data: Data(imageBytes) as CFData) else {
            return nil
        }
        
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: dataProvider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
    
    // MARK: - CoreImage Fallback
    
    private func binarizeWithCoreImage(_ image: CGImage) -> CGImage {
        let ciImage = CIImage(cgImage: image)
        
        // Step 1: Convert to grayscale
        guard let grayscaleFilter = CIFilter(name: "CIColorControls") else {
            return image
        }
        grayscaleFilter.setValue(ciImage, forKey: kCIInputImageKey)
        grayscaleFilter.setValue(0.0, forKey: kCIInputSaturationKey) // Remove color
        grayscaleFilter.setValue(1.3, forKey: kCIInputContrastKey)   // Increase contrast
        
        guard let grayscaleImage = grayscaleFilter.outputImage else {
            return image
        }
        
        // Step 2: Increase exposure to make text white
        guard let exposureFilter = CIFilter(name: "CIExposureAdjust") else {
            return image
        }
        exposureFilter.setValue(grayscaleImage, forKey: kCIInputImageKey)
        exposureFilter.setValue(0.7, forKey: kCIInputEVKey)
        
        guard let exposedImage = exposureFilter.outputImage else {
            return image
        }
        
        // Step 3: Apply threshold (binarization)
        guard let thresholdFilter = CIFilter(name: "CIColorThreshold") else {
            // Fallback: use tone curve for older iOS versions
            return binarizeWithToneCurve(exposedImage, original: image)
        }
        
        thresholdFilter.setValue(exposedImage, forKey: kCIInputImageKey)
        thresholdFilter.setValue(0.7, forKey: "inputThreshold") // Text must be 70%+ brightness
        
        guard let outputImage = thresholdFilter.outputImage,
              let outputCGImage = ciContext.createCGImage(outputImage, from: outputImage.extent) else {
            return image
        }
        
        return outputCGImage
    }
    
    private func binarizeWithToneCurve(_ ciImage: CIImage, original: CGImage) -> CGImage {
        // Use tone curve to create binary effect (works on all iOS versions)
        guard let toneCurveFilter = CIFilter(name: "CIToneCurve") else {
            return original
        }
        
        toneCurveFilter.setValue(ciImage, forKey: kCIInputImageKey)
        toneCurveFilter.setValue(CIVector(x: 0, y: 0), forKey: "inputPoint0")
        toneCurveFilter.setValue(CIVector(x: 0.5, y: 0), forKey: "inputPoint1")
        toneCurveFilter.setValue(CIVector(x: 0.7, y: 1), forKey: "inputPoint2")
        toneCurveFilter.setValue(CIVector(x: 1, y: 1), forKey: "inputPoint3")
        
        guard let outputImage = toneCurveFilter.outputImage,
              let outputCGImage = ciContext.createCGImage(outputImage, from: outputImage.extent) else {
            return original
        }
        
        return outputCGImage
    }
    
    // MARK: - Enhancement Filters
    
    private func enhanceForOCR(_ image: CGImage) -> CGImage {
        let ciImage = CIImage(cgImage: image)
        
        // Sharpen the image
        guard let sharpenFilter = CIFilter(name: "CISharpenLuminance") else {
            return image
        }
        sharpenFilter.setValue(ciImage, forKey: kCIInputImageKey)
        sharpenFilter.setValue(0.8, forKey: kCIInputSharpnessKey)
        
        guard let sharpenedImage = sharpenFilter.outputImage else {
            return image
        }
        
        // Enhance contrast
        guard let contrastFilter = CIFilter(name: "CIColorControls") else {
            return image
        }
        contrastFilter.setValue(sharpenedImage, forKey: kCIInputImageKey)
        contrastFilter.setValue(1.5, forKey: kCIInputContrastKey)
        contrastFilter.setValue(1.2, forKey: kCIInputBrightnessKey)
        
        guard let outputImage = contrastFilter.outputImage,
              let outputCGImage = ciContext.createCGImage(outputImage, from: outputImage.extent) else {
            return image
        }
        
        return outputCGImage
    }
    
    private func denoise(_ image: CGImage) -> CGImage {
        let ciImage = CIImage(cgImage: image)
        
        guard let noiseFilter = CIFilter(name: "CINoiseReduction") else {
            return image
        }
        noiseFilter.setValue(ciImage, forKey: kCIInputImageKey)
        noiseFilter.setValue(0.02, forKey: "inputNoiseLevel")
        noiseFilter.setValue(0.4, forKey: "inputSharpness")
        
        guard let outputImage = noiseFilter.outputImage,
              let outputCGImage = ciContext.createCGImage(outputImage, from: outputImage.extent) else {
            return image
        }
        
        return outputCGImage
    }
}
