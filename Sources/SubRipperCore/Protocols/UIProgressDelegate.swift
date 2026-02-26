import Foundation
import CoreMedia

@MainActor
public protocol UIProgressDelegate: AnyObject {
    func didUpdateProgress(current: TimeInterval, total: TimeInterval, percentage: Double)
    func didExtractSubtitle(_ entry: SubtitleEntry)
    func didComplete(subtitles: [SubtitleEntry])
    func didEncounterError(_ error: Error)
}
