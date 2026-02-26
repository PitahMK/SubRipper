import SwiftUI
import SubRipperCore

struct ContentView: View {
    @State private var viewModel = ExtractionViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // Drop zone or video info
            DropZoneView(viewModel: viewModel)
                .frame(height: 200)

            Divider()

            // Subtitle preview
            SubtitlePreviewView(subtitles: viewModel.extractedSubtitles)
                .frame(minHeight: 200)

            Divider()

            // Settings panel
            SettingsView(
                skipDuplicates: $viewModel.skipDuplicates,
                smartFilterMode: $viewModel.smartFilterMode,
                filterLogos: $viewModel.filterLogos,
                filterByPosition: $viewModel.filterByPosition
            )

            Divider()

            // Progress bar
            ExtractionProgressView(
                progress: viewModel.progress,
                currentTime: viewModel.currentTime,
                totalTime: viewModel.totalTime,
                isProcessing: viewModel.isProcessing
            )
            .padding()

            // Error message
            if let errorMessage = viewModel.errorMessage {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .font(.caption)
                }
                .padding(.horizontal)
                .padding(.bottom, 8)
            }

            // Action buttons
            HStack(spacing: 12) {
                Button(action: {
                    Task {
                        viewModel.startExtraction()
                    }
                }) {
                    Label("Start Extraction", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.videoURL == nil || viewModel.isProcessing)

                Button(action: {
                    viewModel.cancelExtraction()
                }) {
                    Label("Cancel", systemImage: "stop.fill")
                }
                .buttonStyle(.bordered)
                .disabled(!viewModel.isProcessing)

                Spacer()

                Button(action: {
                    viewModel.exportSRT()
                }) {
                    Label("Export SRT", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.extractedSubtitles.isEmpty)
            }
            .padding()
        }
        .frame(minWidth: 700, minHeight: 600)
    }
}
