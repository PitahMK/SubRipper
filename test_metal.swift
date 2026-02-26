#!/usr/bin/env swift

import Metal

print("🎮 Testing Metal availability...")

if let device = MTLCreateSystemDefaultDevice() {
    print("✅ Metal is available!")
    print("   Device: \(device.name)")
    print("   Supports compute: \(device.supportsFamily(.common3))")
    print("   Max threads per threadgroup: \(device.maxThreadsPerThreadgroup)")
    print("   Max threadgroup memory: \(device.maxThreadgroupMemoryLength) bytes")
} else {
    print("❌ Metal is not available on this system")
}
