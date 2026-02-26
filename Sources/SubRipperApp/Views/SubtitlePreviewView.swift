import SwiftUI
import SubRipperCore

struct SubtitlePreviewView: View {
    let subtitles: [SubtitleEntry]

    var body: some View {
        Group {
            if subtitles.isEmpty {
                // Empty state
                VStack(spacing: 12) {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)

                    Text("No subtitles extracted yet")
                        .font(.headline)
                        .foregroundColor(.secondary)

                    Text("Start extraction to see results here")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // Subtitle list
                ScrollViewReader { proxy in
                    List(subtitles) { subtitle in
                        HStack(alignment: .top, spacing: 12) {
                            // Timestamp
                            Text(subtitle.startTimeString)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(.secondary)
                                .frame(width: 80, alignment: .leading)

                            // Text
                            Text(subtitle.text)
                                .font(.body)
                                .textSelection(.enabled)
                        }
                        .padding(.vertical, 4)
                        .id(subtitle.id)
                    }
                    .onChange(of: subtitles.count) { _, newCount in
                        // Auto-scroll to latest subtitle
                        if let last = subtitles.last {
                            withAnimation {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
    }
}
