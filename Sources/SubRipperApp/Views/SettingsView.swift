import SwiftUI

struct SettingsView: View {
    // Removed extraction mode and sensitivity - now always uses adaptive with balanced sensitivity
    @Binding var skipDuplicates: Bool
    @Binding var smartFilterMode: SmartFilterMode
    @Binding var filterLogos: Bool
    @Binding var filterByPosition: Bool

    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup("Settings", isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 16) {
                // Info about adaptive mode (always enabled)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundColor(.green)
                        Text("Adaptive Extraction Enabled")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    
                    Text("Intelligently extracts text only when content changes")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 4)

                // Skip duplicates toggle
                Toggle("Skip Duplicate Frames", isOn: $skipDuplicates)
                    .toggleStyle(.switch)

                Text("Merges consecutive frames with identical text")
                    .font(.caption2)
                    .foregroundColor(.secondary)

                Divider()
                    .padding(.vertical, 4)

                // Smart Filtering Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Smart Filtering")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Picker("Filter Mode", selection: $smartFilterMode) {
                        ForEach(SmartFilterMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(filterModeDescription)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.bottom, 4)

                    Toggle("Filter Logos & Watermarks", isOn: $filterLogos)
                        .toggleStyle(.switch)

                    Toggle("Filter by Position (Bottom subtitles only)", isOn: $filterByPosition)
                        .toggleStyle(.switch)
                }
            }
            .padding()
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var filterModeDescription: String {
        switch smartFilterMode {
        case .off:
            return "Extract all text without filtering"
        case .permissive:
            return "Light filtering - keeps most text"
        case .balanced:
            return "Recommended - filters logos and static text"
        case .aggressive:
            return "Strict filtering - only likely subtitles"
        }
    }
}
