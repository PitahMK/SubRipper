#include <metal_stdlib>
using namespace metal;

/// Binarizes an image to pure black and white for optimal subtitle OCR
/// This removes shadows, anti-aliasing, and transparent backgrounds that cause OCR noise
kernel void binarizeSubtitle(texture2d<float, access::read> inTexture [[texture(0)]],
                             texture2d<float, access::write> outTexture [[texture(1)]],
                             uint2 gid [[thread_position_in_grid]]) {
    
    // Check if we're within bounds
    if (gid.x >= inTexture.get_width() || gid.y >= inTexture.get_height()) {
        return;
    }
    
    // Read pixel color
    float4 color = inTexture.read(gid);
    
    // Calculate luminance (perceived brightness) using standard weights
    // These weights match human eye sensitivity (green is brightest)
    float brightness = dot(color.rgb, float3(0.2126, 0.7152, 0.0722));
    
    // Binarization threshold optimized for white text on video backgrounds
    // Values above 0.75 are likely text, below are likely background/shadows
    float threshold = 0.75;
    
    // Create pure black or white output
    float binaryValue = brightness > threshold ? 1.0 : 0.0;
    
    // Write output (grayscale - R=G=B)
    outTexture.write(float4(float3(binaryValue), 1.0), gid);
}

/// Alternative: Adaptive binarization that considers local contrast
/// This is more sophisticated but slower - better for challenging subtitles
kernel void adaptiveBinarizeSubtitle(texture2d<float, access::read> inTexture [[texture(0)]],
                                     texture2d<float, access::write> outTexture [[texture(1)]],
                                     uint2 gid [[thread_position_in_grid]]) {
    
    if (gid.x >= inTexture.get_width() || gid.y >= inTexture.get_height()) {
        return;
    }
    
    // Sample a small neighborhood around this pixel
    int windowSize = 5;
    float localSum = 0.0;
    int count = 0;
    
    for (int dy = -windowSize; dy <= windowSize; dy++) {
        for (int dx = -windowSize; dx <= windowSize; dx++) {
            int x = int(gid.x) + dx;
            int y = int(gid.y) + dy;
            
            // Check bounds
            if (x >= 0 && x < int(inTexture.get_width()) && 
                y >= 0 && y < int(inTexture.get_height())) {
                float4 sampleColor = inTexture.read(uint2(x, y));
                float luminance = dot(sampleColor.rgb, float3(0.2126, 0.7152, 0.0722));
                localSum += luminance;
                count++;
            }
        }
    }
    
    float localAverage = localSum / float(count);
    
    // Read center pixel
    float4 color = inTexture.read(gid);
    float brightness = dot(color.rgb, float3(0.2126, 0.7152, 0.0722));
    
    // If this pixel is significantly brighter than its surroundings, it's text
    float adaptiveThreshold = localAverage + 0.15;
    float binaryValue = brightness > adaptiveThreshold ? 1.0 : 0.0;
    
    outTexture.write(float4(float3(binaryValue), 1.0), gid);
}
