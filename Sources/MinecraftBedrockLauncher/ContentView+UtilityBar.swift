import AppKit
import SwiftUI

extension ContentView {
    var utilityBar: some View {
        HStack(spacing: 8) {
            Spacer()

            BorderlessButton("Import Minecraft Content", systemImage: "arrow.down.app.dashed") {
                presentContentImportPanel()
            }
            .disabled(model.isImportingContent)

            BorderlessButton("Open Data Folder", systemImage: "folder") {
                NSWorkspace.shared.open(model.dataFolderURL)
            }

            BorderlessButton("Settings", systemImage: "gearshape") {
                openSettings()
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .frame(height: 18)
    }

    var quickLaunchHint: some View {
        Text("Press ⌥ to cancel Quick Launch")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: 18)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
    }
}
