import Foundation

public actor ProgressReporter {
    private let verbose: Bool
    private var totalDuration: TimeInterval = 0
    private var lastUpdateTime: Date = Date()

    public init(verbose: Bool) {
        self.verbose = verbose
    }

    func start(totalDuration: TimeInterval) {
        self.totalDuration = totalDuration
        self.lastUpdateTime = Date()

        if verbose {
            print("Starting extraction from video (duration: \(formatDuration(totalDuration)))")
        }
    }

    func update(currentTime: TimeInterval) {
        // Throttle updates to every 0.5 seconds
        let now = Date()
        guard now.timeIntervalSince(lastUpdateTime) >= 0.5 else {
            return
        }
        lastUpdateTime = now

        let percentage = (currentTime / totalDuration) * 100
        let progressBar = createProgressBar(percentage: percentage)

        if verbose {
            print("\r\(progressBar) \(String(format: "%.1f", percentage))% (\(formatDuration(currentTime)) / \(formatDuration(totalDuration)))", terminator: "")
            fflush(stdout)
        } else {
            print("\r\(progressBar) \(String(format: "%.1f", percentage))%", terminator: "")
            fflush(stdout)
        }
    }

    func finish() {
        print("")
    }

    private func createProgressBar(percentage: Double, width: Int = 40) -> String {
        let filled = Int((percentage / 100.0) * Double(width))
        let empty = width - filled
        return "[" + String(repeating: "=", count: filled) + String(repeating: " ", count: empty) + "]"
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds / 60)
        let secs = Int(seconds.truncatingRemainder(dividingBy: 60))
        return String(format: "%02d:%02d", mins, secs)
    }
}
