import SwiftUI

struct ExtractionProgressView: View {
    let progress: Double
    let currentTime: String
    let totalTime: String
    let isProcessing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Progress bar
            ProgressView(value: progress)
                .progressViewStyle(.linear)

            // Progress info
            HStack {
                if isProcessing {
                    Text("\(Int(progress * 100))%")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                Spacer()

                if isProcessing {
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.caption)
                        Text("\(currentTime) / \(totalTime)")
                            .font(.system(.caption, design: .monospaced))
                    }
                    .foregroundColor(.secondary)
                }
            }
        }
    }
}
