import Foundation

/// High-level operational progress logger for user-facing status updates
public actor OperationalLogger {

    public struct Statistics {
        public var framesProcessed: Int = 0
        public var framesSkipped: Int = 0
        public var subtitlesExtracted: Int = 0
        public var totalDuration: TimeInterval = 0
        public var startTime: Date?
        public var lastProgressReport: Date?
        public var currentTime: TimeInterval = 0

        public var framesTotal: Int {
            framesProcessed + framesSkipped
        }

        public var skipRate: Double {
            guard framesTotal > 0 else { return 0 }
            return Double(framesSkipped) / Double(framesTotal)
        }

        public var elapsedTime: TimeInterval {
            guard let start = startTime else { return 0 }
            return Date().timeIntervalSince(start)
        }

        public var progress: Double {
            guard totalDuration > 0 else { return 0 }
            return min(currentTime / totalDuration, 1.0)
        }

        public var estimatedTimeRemaining: TimeInterval {
            guard progress > 0, elapsedTime > 0 else { return 0 }
            let totalEstimated = elapsedTime / progress
            return max(0, totalEstimated - elapsedTime)
        }
    }

    private var stats = Statistics()
    private var lastProgressPercent: Int = -1
    private let progressReportInterval: TimeInterval = 2.0 // Report every 2 seconds minimum

    public init() {}

    // MARK: - Lifecycle Events

    public func logExtractionStart(duration: TimeInterval, strategy: String) {
        stats = Statistics()
        stats.totalDuration = duration
        stats.startTime = Date()

        print("\n" + String(repeating: "=", count: 80))
        print("🎬 SUBTITLE EXTRACTION STARTED")
        print(String(repeating: "=", count: 80))
        print("📹 Video Duration: \(formatTime(duration))")
        print("🎯 Extraction Strategy: \(strategy)")
        print(String(repeating: "=", count: 80) + "\n")
        fflush(stdout)
    }

    public func logExtractionComplete() {
        let elapsed = stats.elapsedTime
        let avgFrameTime = elapsed / Double(max(stats.framesTotal, 1))

        print("\n" + String(repeating: "=", count: 80))
        print("✅ EXTRACTION COMPLETE")
        print(String(repeating: "=", count: 80))
        print("📊 Final Statistics:")
        print("   • Total frames analyzed: \(stats.framesTotal)")
        print("   • Frames processed: \(stats.framesProcessed)")
        print("   • Frames skipped: \(stats.framesSkipped) (\(String(format: "%.1f%%", stats.skipRate * 100)))")
        print("   • Subtitles extracted: \(stats.subtitlesExtracted)")
        print("   • Total time: \(formatTime(elapsed))")
        print("   • Avg frame processing: \(String(format: "%.1f", avgFrameTime * 1000))ms")

        if stats.framesSkipped > 0 {
            let efficiency = (elapsed * stats.skipRate)
            print("   • Time saved by skipping: ~\(formatTime(efficiency))")
        }

        print(String(repeating: "=", count: 80) + "\n")
        fflush(stdout)
    }

    // MARK: - Progress Updates

    public func updateProgress(currentTime: TimeInterval) {
        stats.currentTime = currentTime

        let progressPercent = Int(stats.progress * 100)
        let shouldReport = shouldReportProgress(progressPercent: progressPercent)

        if shouldReport {
            logProgressReport()
            lastProgressPercent = progressPercent
            stats.lastProgressReport = Date()
        }
    }

    private func shouldReportProgress(progressPercent: Int) -> Bool {
        // Report at milestones (every 10%)
        if progressPercent >= lastProgressPercent + 10 {
            return true
        }

        // Report every N seconds
        if let lastReport = stats.lastProgressReport {
            if Date().timeIntervalSince(lastReport) >= progressReportInterval {
                return true
            }
        } else {
            return true
        }

        return false
    }

    private func logProgressReport() {
        let percent = Int(stats.progress * 100)
        let elapsed = stats.elapsedTime
        let eta = stats.estimatedTimeRemaining

        print("\n" + String(repeating: "-", count: 80))
        print("📊 PROGRESS UPDATE - \(percent)% Complete")
        print(String(repeating: "-", count: 80))
        print("⏱️  Time: \(formatTime(stats.currentTime)) / \(formatTime(stats.totalDuration))")
        print("⏳ Elapsed: \(formatTime(elapsed)) | ETA: \(formatTime(eta))")
        print("📈 Statistics:")
        print("   • Frames analyzed: \(stats.framesTotal)")
        print("   • Frames processed: \(stats.framesProcessed)")
        print("   • Frames skipped: \(stats.framesSkipped) (\(String(format: "%.1f%%", stats.skipRate * 100)))")
        print("   • Subtitles extracted: \(stats.subtitlesExtracted)")

        // Progress bar
        let barWidth = 40
        let filledWidth = Int(stats.progress * Double(barWidth))
        let bar = String(repeating: "█", count: filledWidth) +
                  String(repeating: "░", count: barWidth - filledWidth)
        print("   [\(bar)] \(percent)%")

        print(String(repeating: "-", count: 80))
        fflush(stdout)
    }

    // MARK: - Frame Events

    public func logFrameProcessed() {
        stats.framesProcessed += 1
    }

    public func logFrameSkipped() {
        stats.framesSkipped += 1
    }

    // MARK: - Subtitle Events

    public func logSubtitleExtracted(index: Int, text: String, startTime: TimeInterval, endTime: TimeInterval) {
        stats.subtitlesExtracted += 1

        let duration = endTime - startTime
        let preview = text.prefix(60)

        print("📝 Subtitle #\(index) extracted:")
        print("   ⏱️  \(formatTime(startTime)) → \(formatTime(endTime)) (duration: \(String(format: "%.1fs", duration)))")
        print("   📄 \"\(preview)\(text.count > 60 ? "..." : "")\"")
        fflush(stdout)
    }
    
    public func logOCRResult(time: TimeInterval, textFound: Bool, text: String?, confidence: Float?, filteredOut: Bool = false, reason: String? = nil) {
        if textFound, let text = text {
            if filteredOut {
                print("🔍 @ \(formatTime(time)): Text detected but filtered out")
                print("   📄 \"\(text.prefix(50))\"")
                if let reason = reason {
                    print("   ❌ Reason: \(reason)")
                }
            } else {
                print("✅ @ \(formatTime(time)): Text recognized (confidence: \(String(format: "%.0f%%", (confidence ?? 0) * 100)))")
                print("   📄 \"\(text.prefix(50))\"")
            }
        } else {
            // Uncomment to debug: print("⚪️ @ \(formatTime(time)): No text detected")
        }
        fflush(stdout)
    }
    
    public func logOCRDebug(time: TimeInterval, totalObservations: Int, afterPositionFilter: Int, afterSizeFilter: Int, afterStaticFilter: Int, finalCount: Int) {
        print("🔬 OCR Debug @ \(formatTime(time)):")
        print("   Total observations: \(totalObservations)")
        print("   After position filter: \(afterPositionFilter) (\(totalObservations - afterPositionFilter) removed)")
        print("   After size filter: \(afterSizeFilter) (\(afterPositionFilter - afterSizeFilter) removed)")
        print("   After static filter: \(afterStaticFilter) (\(afterSizeFilter - afterStaticFilter) removed)")
        print("   Final count: \(finalCount) (\(afterStaticFilter - finalCount) removed by pattern analysis)")
        fflush(stdout)
    }

    // MARK: - Metal/GPU Events

    public func logMetalInitialized(deviceName: String) {
        print("\n" + String(repeating: "=", count: 80))
        print("🎮 METAL GPU ACCELERATION ENABLED")
        print(String(repeating: "=", count: 80))
        print("   Device: \(deviceName)")
        print("   All frame comparisons will run on GPU")
        print(String(repeating: "=", count: 80) + "\n")
        fflush(stdout)
    }

    public func logMetalFallback(reason: String) {
        print("\n⚠️  GPU UNAVAILABLE - USING CPU FALLBACK")
        print("   Reason: \(reason)")
        print("   Frame processing will be slower\n")
        fflush(stdout)
    }
    
    public func logMetalOperation(operation: String, details: String) {
        print("   [GPU] \(operation): \(details)")
        fflush(stdout)
    }
    
    public func logMetalShaderExecution(
        shaderName: String,
        inputSize: (width: Int, height: Int),
        outputSize: (width: Int, height: Int),
        threadGroups: (width: Int, height: Int),
        threadsPerGroup: (width: Int, height: Int)
    ) {
        // OPTIMIZATION: Disable per-shader logging - it's called thousands of times and kills performance
        // This logging is only useful for debugging, not production
    }
    
    public func logFrameDifference(
        time: TimeInterval,
        differencePercent: Double,
        threshold: Double,
        changedPixels: Int,
        totalPixels: Int,
        isSignificant: Bool
    ) {
        // OPTIMIZATION: Drastically reduce logging frequency to avoid I/O bottleneck
        // Only log significant changes, and only every 5 seconds
        if isSignificant {
            let timeSinceLastLog = stats.lastProgressReport.map { Date().timeIntervalSince($0) } ?? 999
            if timeSinceLastLog > 5.0 {  // Max once per 5 seconds
                print("   ✅ Significant change detected @ \(formatTime(time)): \(String(format: "%.1f%%", differencePercent * 100))")
                fflush(stdout)
                stats.lastProgressReport = Date()
            }
        }
    }

    // MARK: - Utilities

    private func formatTime(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        let secs = Int(seconds) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        } else {
            return String(format: "%d:%02d", minutes, secs)
        }
    }

    public func getStatistics() -> Statistics {
        return stats
    }
}
