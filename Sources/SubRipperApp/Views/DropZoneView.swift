import SwiftUI
import UniformTypeIdentifiers

struct DropZoneView: View {
    @Bindable var viewModel: ExtractionViewModel
    @State private var isTargeted = false

    var body: some View {
        if let videoURL = viewModel.videoURL {
            // Video info display
            HStack(spacing: 16) {
                if let thumbnail = viewModel.videoThumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 120, height: 80)
                        .cornerRadius(8)
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 120, height: 80)
                        .overlay(
                            Image(systemName: "film")
                                .font(.largeTitle)
                                .foregroundColor(.secondary)
                        )
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(videoURL.lastPathComponent)
                        .font(.headline)
                        .lineLimit(2)

                    if !viewModel.videoDuration.isEmpty {
                        Text("Duration: \(viewModel.videoDuration)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Button("Choose Different Video") {
                        chooseVideo()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }

                Spacer()
            }
            .padding()
        } else {
            // Drop zone
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [10]))
                    .foregroundColor(isTargeted ? .accentColor : .secondary)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(isTargeted ? Color.accentColor.opacity(0.1) : Color.clear)
                    )

                VStack(spacing: 16) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 48))
                        .foregroundColor(isTargeted ? .accentColor : .secondary)

                    Text("Drag and Drop Video Here")
                        .font(.title3)
                        .foregroundColor(isTargeted ? .accentColor : .primary)

                    Text("or")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Button("Choose Video File") {
                        chooseVideo()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
            .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
                handleDrop(providers: providers)
            }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }

        _ = provider.loadObject(ofClass: URL.self) { url, error in
            guard let url = url, error == nil else { return }

            // Validate it's a video file
            let videoExtensions = ["mp4", "mov", "m4v", "avi", "mkv"]
            guard videoExtensions.contains(url.pathExtension.lowercased()) else {
                DispatchQueue.main.async {
                    viewModel.errorMessage = "Please select a valid video file"
                }
                return
            }

            DispatchQueue.main.async {
                viewModel.loadVideo(from: url)
            }
        }

        return true
    }

    private func chooseVideo() {
        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [
            UTType(filenameExtension: "mp4")!,
            UTType(filenameExtension: "mov")!,
            UTType(filenameExtension: "m4v")!,
            UTType(filenameExtension: "avi")!
        ]
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false

        openPanel.begin { response in
            guard response == .OK, let url = openPanel.url else { return }
            viewModel.loadVideo(from: url)
        }
    }
}
