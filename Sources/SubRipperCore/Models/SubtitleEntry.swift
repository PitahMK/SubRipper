import Foundation
import CoreMedia

public struct SubtitleEntry: Equatable, Identifiable {
    public var id: Int { index }

    public let index: Int
    public let startTime: CMTime
    public let endTime: CMTime
    public let text: String
    
    /// Initialize a subtitle entry with validation
    public init(index: Int, startTime: CMTime, endTime: CMTime, text: String) {
        self.index = index
        self.startTime = startTime
        
        // Ensure minimum duration of 0.1 seconds to prevent zero-duration subtitles
        let duration = CMTimeGetSeconds(endTime) - CMTimeGetSeconds(startTime)
        if duration < 0.1 {
            // Extend end time to be at least 0.1 seconds after start
            self.endTime = CMTimeAdd(startTime, CMTime(seconds: 0.1, preferredTimescale: 600))
        } else {
            self.endTime = endTime
        }
        
        self.text = text
    }

    public var startTimeString: String {
        TimeFormatter.formatSRTTime(startTime)
    }

    public var endTimeString: String {
        TimeFormatter.formatSRTTime(endTime)
    }
    
    /// Duration in seconds
    public var duration: Double {
        CMTimeGetSeconds(endTime) - CMTimeGetSeconds(startTime)
    }
    
    /// Check if this subtitle has valid timing (not zero or negative duration)
    public var hasValidTiming: Bool {
        duration >= 0.1
    }

    public func toSRTFormat() -> String {
        """
        \(index)
        \(startTimeString) --> \(endTimeString)
        \(text)

        """
    }
}

extension SubtitleEntry {
    /// Check if text content is similar enough to be considered a duplicate
    func isSimilarTo(_ other: SubtitleEntry, threshold: Double = 0.9) -> Bool {
        let similarity = levenshteinSimilarity(self.text, other.text)
        return similarity >= threshold
    }

    /// Calculate Levenshtein similarity between two strings
    private func levenshteinSimilarity(_ s1: String, _ s2: String) -> Double {
        let distance = levenshteinDistance(s1, s2)
        let maxLength = max(s1.count, s2.count)
        guard maxLength > 0 else { return 1.0 }
        return 1.0 - (Double(distance) / Double(maxLength))
    }

    /// Calculate Levenshtein distance
    private func levenshteinDistance(_ s1: String, _ s2: String) -> Int {
        let a1 = Array(s1)
        let a2 = Array(s2)
        var dist = Array(repeating: Array(repeating: 0, count: a2.count + 1), count: a1.count + 1)

        for i in 0...a1.count {
            dist[i][0] = i
        }

        for j in 0...a2.count {
            dist[0][j] = j
        }

        for i in 1...a1.count {
            for j in 1...a2.count {
                let cost = a1[i-1] == a2[j-1] ? 0 : 1
                dist[i][j] = min(
                    dist[i-1][j] + 1,
                    dist[i][j-1] + 1,
                    dist[i-1][j-1] + cost
                )
            }
        }

        return dist[a1.count][a2.count]
    }
}
