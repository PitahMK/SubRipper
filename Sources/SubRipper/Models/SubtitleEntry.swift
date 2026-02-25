import Foundation
import CoreMedia

struct SubtitleEntry: Equatable {
    let index: Int
    let startTime: CMTime
    let endTime: CMTime
    let text: String

    var startTimeString: String {
        TimeFormatter.formatSRTTime(startTime)
    }

    var endTimeString: String {
        TimeFormatter.formatSRTTime(endTime)
    }

    func toSRTFormat() -> String {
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
