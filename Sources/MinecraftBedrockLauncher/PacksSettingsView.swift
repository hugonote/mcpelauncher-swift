import AppKit
import MinecraftBedrockLauncherCore
import SwiftUI
import UniformTypeIdentifiers

struct PacksSettingsView: View {
    @ObservedObject var model: LauncherViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var packs: [InstalledContentPack] = []
    @State private var alert: ContentImportAlertResult?
    @State private var isShowingImporter = false
    @State private var importConfirmation = ContentImportConfirmation()

    private static let packContentTypes = ["mcpack", "mcaddon", "mctemplate"]
        .compactMap { UTType(filenameExtension: $0) }

    var body: some View {
        SettingsScrollPane {
            SettingsSection(title: "Installed") {
                SettingsFolderButton(title: "Show Minecraft Folder", url: model.paths.minecraftMojangURL)

                Button("Import…") {
                    isShowingImporter = true
                }
                .controlSize(.small)
                .disabled(model.isImportingContent)
            } content: {
                if packs.isEmpty {
                    SettingsEmptyRow(text: "No packs yet\nPacks and world templates you import appear here")
                }
                DividedForEach(items: packs) { pack in
                    row(pack)
                }
            }
        }
        .dismissesOnEscape(dismiss)
        .onAppear(perform: reload)
        .onChange(of: model.isImportingContent) { _, isImporting in
            if !isImporting {
                reload()
            }
        }
        .fileImporter(
            isPresented: $isShowingImporter,
            allowedContentTypes: Self.packContentTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                Task {
                    let result = await model.importContentFiles(urls) { await importConfirmation.confirm($0) }
                    if let result, !result.isCleanSuccess {
                        alert = result
                    }
                }
            case .failure(let error):
                alert = ContentImportAlertResult(title: "Could Not Open Pack Files", message: error.localizedDescription)
            }
        }
        .background(Color.clear.contentImportConfirmationAlert(importConfirmation))
        .alert(alert?.title ?? "", isPresented: isPresenting($alert)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alert?.message ?? "")
        }
    }

    private func row(_ pack: InstalledContentPack) -> some View {
        SettingsRow(
            title: pack.name,
            subtitle: pack.kind.rawValue.capitalized,
            warning: pack.compatibilityWarning.map {
                "Needs Minecraft \($0.requiredVersion), installed \($0.installedVersion)"
            },
            icon: { SettingsRowImage(url: pack.iconURL, systemImage: "square.stack.3d.up") },
            trailing: {
                SettingsActionsMenu(title: "Actions for \(pack.name)", help: "Pack Actions") {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([pack.directoryURL])
                    }
                    Divider()
                    Button("Move to Trash", role: .destructive) {
                        moveToTrash(pack)
                    }
                }
            }
        )
    }

    private func reload() {
        packs = ContentPackImporter().installedPacks(paths: model.paths, installedVersion: model.selectedVersion)
    }

    private func moveToTrash(_ pack: InstalledContentPack) {
        do {
            try FileManager.default.trashItem(at: pack.directoryURL, resultingItemURL: nil)
        } catch {
            alert = ContentImportAlertResult(title: "Could Not Move Pack to Trash", message: error.localizedDescription)
        }
        reload()
    }
}
