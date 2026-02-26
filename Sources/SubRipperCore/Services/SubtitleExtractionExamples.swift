import Foundation
import AVFoundation

/// Example: Extract subtitles where text stays visible for at least 2 seconds
/// 
/// This demonstrates the proper configuration for grouping consecutive frames
/// into single subtitle entries based on duration.

class SubtitleExtractionExample {
    
    // MARK: - Example 1: Extract text visible for 2+ seconds (Your Requirement)
    
    func extractWithTwoSecondMinimum(videoURL: URL, outputURL: URL) async throws {
        print("📹 Extracting subtitles with 2-second minimum duration...")
        
        // Use the pre-configured strict duration setting
        let processor = SubtitleProcessor(
            frameInterval: 0.5,              // Check every 0.5 seconds
            languages: ["fr"],               // French language
            skipDuplicates: true,            // ✅ REQUIRED: Groups frames together
            filterConfig: .strictDuration    // 2-second minimum
        )
        
        let subtitles = try await processor.process(
            inputURL: videoURL,
            outputURL: outputURL
        )
        
        print("✅ Extracted \(subtitles.count) subtitles (all 2+ seconds duration)")
        
        // Print results
        for subtitle in subtitles {
            print("\nSubtitle \(subtitle.index):")
            print("  Time: \(subtitle.startTimeString) → \(subtitle.endTimeString)")
            print("  Duration: \(String(format: "%.2f", subtitle.duration))s")
            print("  Text: \(subtitle.text)")
        }
    }
    
    // MARK: - Example 2: Custom Duration Requirement
    
    func extractWithCustomDuration(
        videoURL: URL, 
        outputURL: URL, 
        minimumDuration: TimeInterval = 3.0
    ) async throws {
        print("📹 Extracting subtitles with \(minimumDuration)-second minimum...")
        
        // Create custom configuration
        let config = SmartTextFilter.FilterConfiguration(
            minimumConfidence: 0.4,              // OCR confidence (0-1)
            minimumSubtitleDuration: minimumDuration,  // Your custom minimum
            textSimilarityThreshold: 0.90,       // 90% similar = same text
            filterStaticText: false,             // Accept static text (lyrics)
            filterByPosition: false,             // Accept text anywhere
            filterBySize: false,                 // Accept all sizes
            useImageClassification: false        // Skip logo detection
        )
        
        let processor = SubtitleProcessor(
            frameInterval: 0.5,
            languages: ["fr"],
            skipDuplicates: true,                // ✅ MUST BE TRUE
            filterConfig: config
        )
        
        let subtitles = try await processor.process(
            inputURL: videoURL,
            outputURL: outputURL
        )
        
        print("✅ Extracted \(subtitles.count) subtitles (all \(minimumDuration)+ seconds)")
    }
    
    // MARK: - Example 3: More Lenient (0.5 seconds minimum)
    
    func extractWithDefaultDuration(videoURL: URL, outputURL: URL) async throws {
        print("📹 Extracting subtitles with default settings...")
        
        let processor = SubtitleProcessor(
            frameInterval: 0.5,
            languages: ["fr"],
            skipDuplicates: true,
            filterConfig: .default               // 0.5-second minimum
        )
        
        let subtitles = try await processor.process(
            inputURL: videoURL,
            outputURL: outputURL
        )
        
        print("✅ Extracted \(subtitles.count) subtitles (all 0.5+ seconds)")
    }
    
    // MARK: - Example 4: Very Strict (5 seconds minimum)
    
    func extractLongSubtitlesOnly(videoURL: URL, outputURL: URL) async throws {
        print("📹 Extracting only long-lasting subtitles (5+ seconds)...")
        
        let config = SmartTextFilter.FilterConfiguration(
            minimumConfidence: 0.5,
            minimumSubtitleDuration: 5.0,        // Very strict: 5 seconds
            textSimilarityThreshold: 0.95,       // Very strict similarity
            filterStaticText: false,
            filterByPosition: false,
            filterBySize: false
        )
        
        let processor = SubtitleProcessor(
            frameInterval: 0.5,
            languages: ["fr"],
            skipDuplicates: true,
            filterConfig: config
        )
        
        let subtitles = try await processor.process(
            inputURL: videoURL,
            outputURL: outputURL
        )
        
        print("✅ Extracted \(subtitles.count) subtitles (all 5+ seconds)")
    }
    
    // MARK: - Example 5: With Progress Reporting
    
    func extractWithProgress(videoURL: URL, outputURL: URL) async throws {
        print("📹 Extracting subtitles with progress reporting...")
        
        // Create a progress reporter with verbose output
        let progressReporter = ProgressReporter(verbose: true)
        
        let processor = SubtitleProcessor(
            frameInterval: 0.5,
            languages: ["fr"],
            skipDuplicates: true,
            filterConfig: .strictDuration,
            progressReporter: progressReporter
        )
        
        let subtitles = try await processor.process(
            inputURL: videoURL,
            outputURL: outputURL
        )
        
        print("✅ Extracted \(subtitles.count) subtitles")
    }
    
    // MARK: - Example 6: Adaptive Frame Extraction (Performance Optimized)
    
    func extractWithAdaptiveFrames(videoURL: URL, outputURL: URL) async throws {
        print("📹 Extracting subtitles with adaptive frame extraction...")
        
        // Configure adaptive extraction (extracts more frames when content changes)
        let adaptiveConfig = FrameDifferenceDetector.Configuration(
            changeThreshold: 0.15,          // 15% change triggers extraction
            focusSubtitleRegion: false,     // Check entire frame
            maximumSkipDuration: 1.0        // Extract at least every 1 second
        )
        
        let processor = SubtitleProcessor(
            extractionStrategy: .adaptive(adaptiveConfig),
            languages: ["fr"],
            skipDuplicates: true,
            filterConfig: .strictDuration
        )
        
        let subtitles = try await processor.process(
            inputURL: videoURL,
            outputURL: outputURL
        )
        
        print("✅ Extracted \(subtitles.count) subtitles (adaptive)")
    }
    
    // MARK: - Example 7: Complete Control
    
    func extractWithFullControl(videoURL: URL, outputURL: URL) async throws {
        print("📹 Extracting subtitles with full control over all parameters...")
        
        let config = SmartTextFilter.FilterConfiguration(
            subtitleRegion: .anywhere,           // Position filter
            minimumTextHeight: 0.02,             // Size filter (min)
            maximumTextHeight: 0.15,             // Size filter (max)
            staticTextThreshold: 5,              // Static text detection
            positionTolerance: 0.05,             // Position variance
            minimumConfidence: 0.4,              // OCR confidence
            minimumSubtitleDuration: 2.0,        // ⭐ Duration filter
            textSimilarityThreshold: 0.85,       // ⭐ Similarity matching
            filterStaticText: false,             // Disable logo filtering
            filterByPosition: false,             // Disable position filtering
            filterBySize: false,                 // Disable size filtering
            useImageClassification: false        // Disable logo detection
        )
        
        let processor = SubtitleProcessor(
            frameInterval: 0.5,                  // Frame extraction interval
            languages: ["fr", "en"],             // Languages to recognize
            skipDuplicates: true,                // ⭐ Enable frame grouping
            filterConfig: config
        )
        
        let subtitles = try await processor.process(
            inputURL: videoURL,
            outputURL: outputURL
        )
        
        print("✅ Extracted \(subtitles.count) subtitles")
    }
    
    // MARK: - Example 8: Filter Results After Extraction
    
    func extractAndFilter(videoURL: URL, outputURL: URL) async throws {
        print("📹 Extract all, then filter by duration...")
        
        // First extract with lenient settings
        let processor = SubtitleProcessor(
            frameInterval: 0.5,
            languages: ["fr"],
            skipDuplicates: true,
            filterConfig: .extractAll            // Permissive: 0.3s minimum
        )
        
        let allSubtitles = try await processor.process(inputURL: videoURL)
        
        // Then filter manually for 2+ seconds
        let filteredSubtitles = allSubtitles.filter { subtitle in
            subtitle.duration >= 2.0
        }
        
        print("📊 Total extracted: \(allSubtitles.count)")
        print("📊 After 2s filter: \(filteredSubtitles.count)")
        
        // Generate SRT with filtered results
        let generator = SRTGenerator()
        try generator.generate(from: filteredSubtitles, outputURL: outputURL)
    }
    
    // MARK: - Example 9: Real-World Usage
    
    func processVideo(inputPath: String, outputPath: String) async throws {
        let videoURL = URL(fileURLWithPath: inputPath)
        let srtURL = URL(fileURLWithPath: outputPath)
        
        print("🎬 Processing: \(videoURL.lastPathComponent)")
        print("💾 Output: \(srtURL.lastPathComponent)")
        print(String(repeating: "-", count: 60))
        
        // Your requirement: Text must stay for 2+ seconds
        let processor = SubtitleProcessor(
            frameInterval: 0.5,              // Check every 0.5s
            languages: ["fr"],               // French
            skipDuplicates: true,            // Group frames ✅
            filterConfig: .strictDuration    // 2s minimum ✅
        )
        
        let startTime = Date()
        
        let subtitles = try await processor.process(
            inputURL: videoURL,
            outputURL: srtURL
        )
        
        let elapsed = Date().timeIntervalSince(startTime)
        
        print(String(repeating: "-", count: 60))
        print("✅ Processing complete!")
        print("   Extracted: \(subtitles.count) subtitles")
        print("   Time: \(String(format: "%.1f", elapsed))s")
        print("   Output: \(srtURL.path)")
    }
}

// MARK: - Usage Example

// In your app:
/*

let example = SubtitleExtractionExample()

// For 2-second minimum (your requirement):
try await example.extractWithTwoSecondMinimum(
    videoURL: URL(fileURLWithPath: "video.mp4"),
    outputURL: URL(fileURLWithPath: "subtitles.srt")
)

// Or use the convenience method:
try await example.processVideo(
    inputPath: "/path/to/video.mp4",
    outputPath: "/path/to/output.srt"
)

// With progress reporting:
try await example.extractWithProgress(
    videoURL: URL(fileURLWithPath: "video.mp4"),
    outputURL: URL(fileURLWithPath: "subtitles.srt")
)

*/
