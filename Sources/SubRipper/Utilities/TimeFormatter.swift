import CoreMedia
import Foundation

enum TimeFormatter {
    /// Format CMTime to SRT timestamp format: HH:MM:SS,mmm
    static func formatSRTTime(_ time: CMTime) -> String {
        let totalSeconds = CMTimeGetSeconds(time)

        let hours = Int(totalSeconds / 3600)
        let minutes = Int((totalSeconds.truncatingRemainder(dividingBy: 3600)) / 60)
        let seconds = Int(totalSeconds.truncatingRemainder(dividingBy: 60))
        let milliseconds = Int((totalSeconds.truncatingRemainder(dividingBy: 1)) * 1000)

        return String(format: "%02d:%02d:%02d,%03d", hours, minutes, seconds, milliseconds)
    }

    /// Parse SRT timestamp to CMTime (useful for testing)
    static func parseSRTTime(_ timeString: String) -> CMTime? {
        let components = timeString.split(separator: ":")
        guard components.count == 3 else { return nil }

        let hours = Int(components[0]) ?? 0
        let minutes = Int(components[1]) ?? 0

        let secondsAndMs = components[2].split(separator: ",")
        guard secondsAndMs.count == 2 else { return nil }

        let seconds = Int(secondsAndMs[0]) ?? 0
        let milliseconds = Int(secondsAndMs[1]) ?? 0

        let totalSeconds = Double(hours * 3600 + minutes * 60 + seconds) + Double(milliseconds) / 1000.0

        return CMTime(seconds: totalSeconds, preferredTimescale: 600)
    }
}
