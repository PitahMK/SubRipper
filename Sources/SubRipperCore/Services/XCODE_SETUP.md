# Xcode Setup for Metal Shaders

## Adding Shaders.metal to Your Project

### Step 1: Add the File
1. In Xcode, right-click your project folder
2. Choose "Add Files to [Your Project]..."
3. Select `Shaders.metal`
4. ✅ Check "Copy items if needed"
5. ✅ Check your app target
6. Click "Add"

### Step 2: Verify Compilation
1. Select your project in the Project Navigator
2. Select your target
3. Go to "Build Phases" tab
4. Expand "Compile Sources"
5. ✅ Verify `Shaders.metal` is listed

### Step 3: Build Settings (if needed)
If you get Metal compilation errors:

1. Select your target
2. Go to "Build Settings" tab
3. Search for "Metal"
4. Set these values:
   - **Metal Compiler - Deployment**: Match your minimum iOS version
   - **Metal Compiler - Language**: metal2.4 (or latest available)
   - **Enable Metal Validation**: Yes (Debug), No (Release)

## Troubleshooting

### Error: "Use of undeclared identifier 'binarizeSubtitle'"

**Cause**: Metal shader not compiling or not found

**Fix**:
```swift
// In ImagePreprocessor.swift, check this section:
if let function = library?.makeFunction(name: "binarizeSubtitle") {
    self.pipelineState = try? device.makeComputePipelineState(function: function)
} else {
    print("⚠️ Metal function 'binarizeSubtitle' not found - using CoreImage fallback")
    self.pipelineState = nil
}
```

If you see the warning, the shader isn't compiling. Check:
1. `Shaders.metal` is in your target's compile sources
2. No syntax errors in `Shaders.metal`
3. Metal is supported on your build target

### Error: "Metal device not available"

**Cause**: Running on Simulator or old device

**Fix**: This is expected! The code automatically falls back to CoreImage:
```swift
if let device = device {
    // Metal available - fast path
} else {
    // Simulator or no Metal - CoreImage fallback (still works!)
}
```

### Error: "Cannot find 'ImagePreprocessor' in scope"

**Cause**: `ImagePreprocessor.swift` not added to target

**Fix**:
1. Select `ImagePreprocessor.swift` in Project Navigator
2. Open File Inspector (right panel)
3. Under "Target Membership", check your app target

## Verifying Metal Works

Add this to your console to verify Metal is active:

```swift
// In ImagePreprocessor.swift - init()
if let device = device {
    print("🎮 Metal GPU available: \(device.name)")
    print("   Using hardware-accelerated binarization")
} else {
    print("⚠️ Metal not available, using CoreImage fallback")
}
```

Expected output on your M4 Pro:
```
🎮 Metal GPU available: Apple M4 Pro
   Using hardware-accelerated binarization
```

## Alternative: Swift-Only Implementation

If you have issues with Metal, you can remove the Metal dependency entirely:

```swift
// In ImagePreprocessor.swift - preprocess()
case .binarize:
    // Remove Metal attempt, use CoreImage directly
    return binarizeWithCoreImage(image)
```

This will still work great, just slightly slower (~15ms vs ~5ms per frame).

## Performance Verification

Test both paths and compare:

```swift
let start = Date()
let preprocessed = await preprocessor.preprocess(image)
let elapsed = Date().timeIntervalSince(start)
print("Preprocessing took: \(elapsed * 1000)ms")
```

Expected times:
- **Metal**: 3-7ms
- **CoreImage**: 10-20ms
- **Simulator**: 20-50ms (CoreImage only)

Both are fast enough for real-time processing!
