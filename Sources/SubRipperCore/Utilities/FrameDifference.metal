#include <metal_stdlib>
using namespace metal;

/// Compute shader that calculates the difference between two frames
/// OPTIMIZED: Samples every 4th pixel for 16x speedup while maintaining accuracy
/// Runs in parallel across sampled pixels on the GPU
kernel void frameDifference(
    texture2d<float, access::read> previousFrame [[texture(0)]],
    texture2d<float, access::read> currentFrame [[texture(1)]],
    device atomic_uint* differenceCount [[buffer(0)]],
    constant float& threshold [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    // OPTIMIZATION: Sample every 4th pixel (16x less work, still accurate for scene changes)
    uint2 samplePos = gid * 4;

    // Check bounds
    if (samplePos.x >= currentFrame.get_width() || samplePos.y >= currentFrame.get_height()) {
        return;
    }

    // Read pixels from both frames at sampled position
    float4 prev = previousFrame.read(samplePos);
    float4 curr = currentFrame.read(samplePos);

    // Calculate luminance using ITU-R BT.709 coefficients
    float prevLum = 0.2126 * prev.r + 0.7152 * prev.g + 0.0722 * prev.b;
    float currLum = 0.2126 * curr.r + 0.7152 * curr.g + 0.0722 * curr.b;

    // Calculate absolute difference
    float diff = abs(prevLum - currLum);

    // If difference exceeds threshold, increment counter
    if (diff > threshold) {
        atomic_fetch_add_explicit(differenceCount, 1, memory_order_relaxed);
    }
}

/// Compute shader for downsampling an image (for faster comparison)
kernel void downsampleImage(
    texture2d<float, access::read> sourceTexture [[texture(0)]],
    texture2d<float, access::write> destTexture [[texture(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    // Check bounds
    if (gid.x >= destTexture.get_width() || gid.y >= destTexture.get_height()) {
        return;
    }

    // Sample 2x2 block from source and average
    uint2 sourcePos = gid * 2;

    float4 sample1 = sourceTexture.read(sourcePos + uint2(0, 0));
    float4 sample2 = sourceTexture.read(sourcePos + uint2(1, 0));
    float4 sample3 = sourceTexture.read(sourcePos + uint2(0, 1));
    float4 sample4 = sourceTexture.read(sourcePos + uint2(1, 1));

    float4 average = (sample1 + sample2 + sample3 + sample4) * 0.25;

    destTexture.write(average, gid);
}

/// Compute shader to focus on subtitle region only (bottom third of frame)
kernel void extractSubtitleRegion(
    texture2d<float, access::read> sourceTexture [[texture(0)]],
    texture2d<float, access::write> destTexture [[texture(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    // Check bounds
    if (gid.x >= destTexture.get_width() || gid.y >= destTexture.get_height()) {
        return;
    }

    // Calculate source position (bottom third of source image)
    uint sourceHeight = sourceTexture.get_height();
    uint regionStartY = (sourceHeight * 2) / 3;

    uint2 sourcePos = uint2(gid.x, regionStartY + gid.y);

    float4 pixel = sourceTexture.read(sourcePos);
    destTexture.write(pixel, gid);
}
