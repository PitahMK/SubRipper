# Common Use Cases & Code Examples

## Basic Usage

### Standard Subtitle Extraction
```swift
import SubRipperCore

// Initialize with default settings (recommended for most videos)
let processor = await SubtitleProcessor(
    extractionStrategy: .adaptive(FrameExtractor.AdaptiveConfig()),
    languages: ["fr-FR"],
    skipDuplicates: true,
    filterConfig: .default  // Position/static filters OFF, good for music videos
)

// Process video
let subtitles = try await processor.process(
    inputURL: videoURL,
    outputURL: srtURL
)

print("Extracted \(subtitles.count) subtitles")
```

---

## Advanced Configurations

### For Clean, Professional Videos
```swift
// Use aggressive filtering for movies/TV shows with logos
let processor = await SubtitleProcessor(
    extractionStrategy: .adaptive(FrameExtractor.AdaptiveConfig()),
    languages: ["en-US"],
    skipDuplicates: true,
    filterConfig: .aggressive  // Enable all filters
)

// Custom text recognizer for maximum quality
let textRecognizer = TextRecognizer(
    languages: ["en-US"],
    recognitionLevel: .accurate,  // Best quality
    filterConfig: .aggressive,
    preprocessingMode: .binarize  // Clean black/white
)
```

### For Music Videos with Lyrics
```swift
// Disable filters that would remove static lyrics
let filterConfig = SmartTextFilter.FilterConfiguration(
    subtitleRegion: .anywhere,      // Accept text anywhere on screen
    filterStaticText: false,        // Don't filter static lyrics
    filterByPosition: false,        // Accept all positions
    filterBySize: false,            // Accept all sizes
    useImageClassification: false   // Skip logo detection
)

let processor = await SubtitleProcessor(
    extractionStrategy: .adaptive(FrameExtractor.AdaptiveConfig()),
    languages: ["fr-FR"],
    skipDuplicates: true,  // Still remove duplicate frames
    filterConfig: filterConfig
)
```

### For Noisy/Low-Quality Videos
```swift
// Maximum preprocessing for challenging videos
let textRecognizer = TextRecognizer(
    languages: ["en-US"],
    recognitionLevel: .accurate,      // Best OCR quality
    filterConfig: .default,
    preprocessingMode: .aggressive    // Denoise + enhance + binarize
)

// More lenient confidence threshold
// In TextRecognizer.swift, modify:
let highConfidenceTexts = recognizedTexts.filter { $0.confidence > 0.20 }
```

### For Fast Processing (Real-Time)
```swift
// Sacrifice some quality for speed
let textRecognizer = TextRecognizer(
    languages: ["en-US"],
    recognitionLevel: .fast,         // 50% faster
    filterConfig: .default,
    preprocessingMode: .enhance      // Skip binarization
)

// Process fewer frames
let adaptiveConfig = FrameExtractor.AdaptiveConfig(
    changeThreshold: 0.02,  // Higher threshold = fewer frames processed
    minimumInterval: 1.0     // At least 1 second between frames
)
```

---

## Custom Preprocessing

### Custom Binarization Threshold
```metal
// In Shaders.metal, adjust threshold for your videos

// Standard (default)
float threshold = 0.75;

// For dim subtitles
float threshold = 0.65;  // Lower = accept dimmer text

// For very bright backgrounds
float threshold = 0.85;  // Higher = only accept very bright text
```

### Custom Preprocessing Pipeline
```swift
// Create custom image processor
let preprocessor = ImagePreprocessor(mode: .aggressive)

// Use directly before OCR
let cleanImage = await preprocessor.preprocess(frame)
let text = try await textRecognizer.recognizeTextLines(in: cleanImage)
```

---

## Filtering Customization

### Custom Region Detection
```swift
// Define custom subtitle region
extension SmartTextFilter.SubtitleRegion {
    static var topAndBottom: SmartTextFilter.SubtitleRegion {
        return .custom { boundingBox in
            let centerY = boundingBox.midY
            // Accept top 30% and bottom 30%, reject middle
            return centerY < 0.30 || centerY > 0.70
        }
    }
}

// Note: Requires adding a .custom case to the enum:
// case custom((CGRect) -> Bool)
```

### Add Custom Noise Patterns
```swift
// In SmartTextFilter.swift - isGibberish()

// Add your specific noise patterns
let noisePatterns = [
    // Default patterns
    "&8", "Ef&", "tEU", "AirroMATIQUE",
    
    // Your custom patterns
    "YOUR_CHANNEL_NAME",  // Filter your watermark
    "PATREON.COM",        // Filter donation messages
    "TIKTOK:",            // Filter social media
]
```

### Custom Confidence Calculation
```swift
// In TextRecognizer.swift, customize how confidence is combined

// Default: Multiply
confidence: topCandidate.confidence * analysis.confidence

// Alternative: Average (more lenient)
confidence: (topCandidate.confidence + analysis.confidence) / 2

// Alternative: Minimum (stricter)
confidence: min(topCandidate.confidence, analysis.confidence)

// Alternative: Weighted average
confidence: (topCandidate.confidence * 0.6) + (analysis.confidence * 0.4)
```

---

## Error Handling

### Robust Error Handling
```swift
do {
    let subtitles = try await processor.process(
        inputURL: videoURL,
        outputURL: srtURL
    )
    
    if subtitles.isEmpty {
        print("⚠️ No subtitles found")
        print("Suggestions:")
        print("  - Check video has visible text")
        print("  - Try .aggressive preprocessing mode")
        print("  - Lower confidence threshold")
        print("  - Check language setting: \(languages)")
    } else {
        print("✅ Success! Extracted \(subtitles.count) subtitles")
    }
    
} catch ExtractionError.noTextDetected {
    print("❌ No text detected in video")
    print("Troubleshooting:")
    print("  1. Verify video has subtitles/text")
    print("  2. Try different preprocessing mode")
    print("  3. Check language setting")
    
} catch ExtractionError.fileWriteFailed(let reason) {
    print("❌ Failed to write SRT file: \(reason)")
    print("Check file permissions and disk space")
    
} catch {
    print("❌ Unexpected error: \(error)")
}
```

---

## Progress Tracking

### Real-Time Progress Updates
```swift
// Implement delegate
class MyViewController: UIViewController, UIProgressDelegate {
    
    func didUpdateProgress(current: Double, total: Double, percentage: Double) {
        DispatchQueue.main.async {
            self.progressLabel.text = "\(Int(percentage))%"
            self.progressBar.progress = Float(percentage / 100)
            self.statusLabel.text = "Processing: \(formatTime(current)) / \(formatTime(total))"
        }
    }
    
    func didExtractSubtitle(_ subtitle: SubtitleEntry) {
        DispatchQueue.main.async {
            // Add to preview list
            self.subtitles.append(subtitle)
            self.tableView.reloadData()
        }
    }
    
    func didComplete(subtitles: [SubtitleEntry]) {
        DispatchQueue.main.async {
            self.progressBar.isHidden = true
            self.exportButton.isEnabled = true
            print("✅ Completed! \(subtitles.count) subtitles extracted")
        }
    }
}

// Use with processor
let processor = await SubtitleProcessor(
    extractionStrategy: .adaptive(...),
    languages: ["en-US"],
    skipDuplicates: true,
    delegate: self  // Pass delegate
)
```

---

## Testing & Validation

### Validate Output Quality
```swift
func validateSubtitles(_ subtitles: [SubtitleEntry]) -> ValidationResult {
    var issues: [String] = []
    
    // Check for gibberish
    let gibberishPatterns = ["&8", "￿", "Ef&"]
    for subtitle in subtitles {
        for pattern in gibberishPatterns {
            if subtitle.text.contains(pattern) {
                issues.append("Gibberish found: \(pattern) in entry #\(subtitle.index)")
            }
        }
    }
    
    // Check for zero-duration
    let zeroDuration = subtitles.filter { $0.duration < 0.1 }
    if !zeroDuration.isEmpty {
        issues.append("\(zeroDuration.count) zero-duration subtitles")
    }
    
    // Check for overlapping timestamps
    for i in 0..<subtitles.count-1 {
        let current = subtitles[i]
        let next = subtitles[i+1]
        if CMTimeGetSeconds(current.endTime) > CMTimeGetSeconds(next.startTime) {
            issues.append("Overlap between #\(current.index) and #\(next.index)")
        }
    }
    
    // Check text length
    let tooLong = subtitles.filter { $0.text.count > 300 }
    if !tooLong.isEmpty {
        issues.append("\(tooLong.count) very long subtitles (>300 chars)")
    }
    
    return ValidationResult(
        isValid: issues.isEmpty,
        issues: issues
    )
}

struct ValidationResult {
    let isValid: Bool
    let issues: [String]
}
```

### Test with Sample Frame
```swift
// Test preprocessing on a single frame
func testPreprocessing(frame: CGImage) async {
    let preprocessor = ImagePreprocessor(mode: .binarize)
    
    let start = Date()
    let processed = await preprocessor.preprocess(frame)
    let elapsed = Date().timeIntervalSince(start) * 1000
    
    print("Preprocessing took: \(elapsed)ms")
    
    // Save both for comparison
    saveImage(frame, to: "original.png")
    saveImage(processed, to: "preprocessed.png")
    
    // Compare
    print("Original size: \(frame.width)x\(frame.height)")
    print("Processed size: \(processed.width)x\(processed.height)")
}
```

---

## Performance Optimization

### Batch Processing Multiple Videos
```swift
func processVideos(_ urls: [URL]) async {
    // Reuse processor for efficiency
    let processor = await SubtitleProcessor(
        extractionStrategy: .adaptive(...),
        languages: ["en-US"],
        skipDuplicates: true
    )
    
    for (index, url) in urls.enumerated() {
        print("Processing video \(index+1)/\(urls.count)")
        
        let outputURL = url.deletingPathExtension().appendingPathExtension("srt")
        
        do {
            let subtitles = try await processor.process(
                inputURL: url,
                outputURL: outputURL
            )
            print("✅ \(url.lastPathComponent): \(subtitles.count) subtitles")
        } catch {
            print("❌ \(url.lastPathComponent): \(error)")
        }
    }
}
```

### Parallel Frame Processing (Advanced)
```swift
// Process multiple frames in parallel (for non-sequential analysis)
func analyzeFramesInParallel(_ frames: [CGImage]) async throws -> [RecognizedText] {
    let textRecognizer = TextRecognizer(
        languages: ["en-US"],
        recognitionLevel: .accurate,
        preprocessingMode: .binarize
    )
    
    return try await withThrowingTaskGroup(of: [RecognizedText].self) { group in
        for frame in frames {
            group.addTask {
                return try await textRecognizer.recognizeText(in: frame)
            }
        }
        
        var allResults: [RecognizedText] = []
        for try await results in group {
            allResults.append(contentsOf: results)
        }
        return allResults
    }
}
```

---

## Debug Helpers

### Verbose Logging
```swift
// Enable detailed logging
let opLogger = OperationalLogger()

let textRecognizer = TextRecognizer(
    languages: ["en-US"],
    recognitionLevel: .accurate,
    filterConfig: .default,
    preprocessingMode: .binarize,
    logger: opLogger  // Pass logger for detailed output
)

// Check logs for:
// 🔬 RAW OCR: Found 3 text observations
// ✅ KEPT: "subtitle text" (conf: 80%)
// ❌ REJECTED: "gibberish" (isLikelySubtitle: false)
```

### Save Preprocessed Frames
```swift
// Save frames to see preprocessing results
func debugPreprocessing(videoURL: URL, outputDir: URL) async throws {
    let extractor = try await FrameExtractor(videoURL: videoURL)
    let preprocessor = ImagePreprocessor(mode: .binarize)
    
    let frames = try await extractor.extractFrames(
        strategy: .fixedInterval(1.0),
        logger: nil
    )
    
    var count = 0
    for await (frame, time) in frames {
        let preprocessed = await preprocessor.preprocess(frame)
        
        let filename = "frame_\(String(format: "%06.2f", CMTimeGetSeconds(time))).png"
        let url = outputDir.appendingPathComponent(filename)
        
        saveImage(preprocessed, to: url)
        count += 1
        
        if count >= 10 { break }  // Save first 10 frames
    }
    
    print("Saved \(count) preprocessed frames to \(outputDir)")
}
```

---

## Integration Examples

### SwiftUI Integration
```swift
struct SubtitleExtractorView: View {
    @State private var videoURL: URL?
    @State private var progress: Double = 0
    @State private var subtitles: [SubtitleEntry] = []
    @State private var isProcessing = false
    
    var body: some View {
        VStack {
            // Video picker
            Button("Select Video") {
                // Show file picker
            }
            
            if isProcessing {
                ProgressView(value: progress) {
                    Text("Processing: \(Int(progress * 100))%")
                }
            }
            
            // Subtitle preview
            List(subtitles) { subtitle in
                VStack(alignment: .leading) {
                    Text(subtitle.text)
                        .font(.body)
                    Text("\(subtitle.startTimeString) → \(subtitle.endTimeString)")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
            
            if !subtitles.isEmpty {
                Button("Export SRT") {
                    exportSRT()
                }
            }
        }
    }
    
    func processVideo() async {
        guard let videoURL = videoURL else { return }
        isProcessing = true
        
        let processor = await SubtitleProcessor(
            extractionStrategy: .adaptive(...),
            languages: ["en-US"],
            skipDuplicates: true
        )
        
        do {
            let result = try await processor.process(
                inputURL: videoURL,
                outputURL: nil  // Don't save yet
            )
            
            await MainActor.run {
                self.subtitles = result
                self.isProcessing = false
            }
        } catch {
            print("Error: \(error)")
            isProcessing = false
        }
    }
}
```

### Command Line Tool
```swift
import Foundation
import ArgumentParser
import SubRipperCore

@main
struct SubRipperCLI: AsyncParsableCommand {
    @Argument(help: "Input video file")
    var input: String
    
    @Option(help: "Output SRT file (default: same as input)")
    var output: String?
    
    @Option(help: "Language code (e.g., en-US, fr-FR)")
    var language: String = "en-US"
    
    @Flag(help: "Use aggressive preprocessing")
    var aggressive = false
    
    @Flag(help: "Enable verbose logging")
    var verbose = false
    
    mutating func run() async throws {
        let inputURL = URL(fileURLWithPath: input)
        let outputURL = URL(fileURLWithPath: output ?? input)
            .deletingPathExtension()
            .appendingPathExtension("srt")
        
        print("📹 Input: \(inputURL.lastPathComponent)")
        print("📝 Output: \(outputURL.lastPathComponent)")
        print("🌍 Language: \(language)")
        
        let preprocessingMode: ImagePreprocessor.PreprocessingMode = aggressive ? .aggressive : .binarize
        
        let processor = await SubtitleProcessor(
            extractionStrategy: .adaptive(FrameExtractor.AdaptiveConfig()),
            languages: [language],
            skipDuplicates: true,
            filterConfig: .default
        )
        
        let subtitles = try await processor.process(
            inputURL: inputURL,
            outputURL: outputURL
        )
        
        print("✅ Success! Extracted \(subtitles.count) subtitles")
        print("📄 Saved to: \(outputURL.path)")
    }
}
```

---

## Tips & Best Practices

### 1. Choose the Right Preprocessing Mode
```swift
// Start with .binarize, adjust if needed
.binarize    // 95% of cases - best balance ✅
.aggressive  // Very noisy videos or low resolution
.enhance     // Clean videos, just need slight improvement
.none        // Testing or already perfect video
```

### 2. Adjust Based on Video Type
```swift
// Movie/TV Show with logos
filterConfig: .aggressive

// Music video with lyrics
filterConfig: .default

// Tutorial/educational
filterConfig: .permissive
```

### 3. Language Settings Matter
```swift
// Always specify correct language for best results
languages: ["fr-FR"]  // French
languages: ["en-US"]  // English
languages: ["es-ES"]  // Spanish
languages: ["ja-JP"]  // Japanese

// Multiple languages (if video has mixed text)
languages: ["en-US", "es-ES"]
```

### 4. Monitor Performance
```swift
// Add timing to identify bottlenecks
let start = Date()
let subtitles = try await processor.process(...)
let elapsed = Date().timeIntervalSince(start)

print("Processed \(duration)s video in \(elapsed)s")
print("Speed ratio: \(duration/elapsed)x real-time")
```

### 5. Validate Output
```swift
// Always check for common issues
let validation = validateSubtitles(subtitles)
if !validation.isValid {
    print("⚠️ Quality issues found:")
    validation.issues.forEach { print("  - \($0)") }
}
```

---

These examples should cover most common use cases. Mix and match as needed for your specific requirements!
