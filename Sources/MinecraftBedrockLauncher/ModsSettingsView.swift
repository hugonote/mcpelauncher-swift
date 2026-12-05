import AppKit
import MinecraftBedrockLauncherCore
import SwiftUI
import UniformTypeIdentifiers

struct ModsSettingsView: View {
    @ObservedObject var model: LauncherViewModel
    @StateObject private var mods: ModsViewModel
    @Environment(\.dismiss) private var dismiss

    @AppStorage(LauncherPreferences.suppressModInstallWarningKey)
    private var suppressModInstallWarning = false

    @State private var itemPendingInstall: ModCatalogItem?
    @State private var modPendingRemoval: InstalledMod?
    @State private var isShowingFileImporter = false

    init(model: LauncherViewModel) {
        self.model = model
        _mods = StateObject(wrappedValue: ModsViewModel(paths: model.paths))
    }

    var body: some View {
        SettingsScrollPane {
            VStack(alignment: .leading, spacing: 18) {
                SettingsSection(title: "Installed") {
                    SettingsFolderButton(title: "Show Mods Folder", url: mods.modsFolderURL)

                    Button("Add from File…") {
                        isShowingFileImporter = true
                    }
                    .controlSize(.small)
                    .disabled(mods.isImporting)
                } content: {
                    if mods.installed.isEmpty {
                        SettingsEmptyRow(text: "No mods installed\nGet one below or add a file")
                    }
                    DividedForEach(items: mods.installed) { mod in
                        installedRow(mod)
                    }
                }

                SettingsSection(title: "Available") {
                    if mods.catalog.isEmpty {
                        catalogPlaceholder
                    }
                    DividedForEach(items: mods.catalog) { item in
                        catalogRow(item)
                    }
                }
            }
        }
        .dismissesOnEscape(dismiss)
        .task {
            await mods.loadCatalog(minecraftVersionName: model.selectedVersion?.versionName)
        }
        .fileImporter(
            isPresented: $isShowingFileImporter,
            allowedContentTypes: Self.modContentTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                Task { await mods.importFiles(urls) }
            case .failure(let error):
                mods.errorMessage = error.localizedDescription
            }
        }
        .fileDialogMessage("Choose mod libraries (.so) or archives (.zip) built for arm64-v8a.")
        .fileDialogConfirmationLabel("Add")
        .background {
            Color.clear
                .alert(
                    "Install \(itemPendingInstall?.displayName ?? "mod")?",
                    isPresented: isPresenting($itemPendingInstall),
                    presenting: itemPendingInstall
                ) { item in
                    Button("Install") {
                        Task { await mods.install(item) }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: { item in
                    Text("This downloads native code from \(item.assetURL.host() ?? "the mod's website") and loads it into Minecraft. Install it only if you trust its author.")
                }
                .dialogSuppressionToggle(isSuppressed: $suppressModInstallWarning)
        }
        .confirmationDialog(
            "Move \(modPendingRemoval?.name ?? "mod") to the Trash?",
            isPresented: isPresenting($modPendingRemoval),
            presenting: modPendingRemoval
        ) { mod in
            Button("Move to Trash", role: .destructive) {
                mods.remove(mod)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The mod's files will be moved to the Trash.")
        }
        .alert("Could Not Change Mod", isPresented: isPresenting($mods.errorMessage)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(mods.errorMessage ?? "")
        }
    }

    private static let modContentTypes: [UTType] =
        [.zip] + [UTType(filenameExtension: "so")].compactMap { $0 }

    private func installedRow(_ mod: InstalledMod) -> some View {
        let versionName = model.selectedVersion?.versionName
        let isSkipped = !mod.supports(minecraftVersionName: versionName)
        return SettingsRow(
            title: mod.name,
            subtitle: isSkipped
                ? "Not loaded: needs Minecraft \(mod.minecraftRequirement ?? "")"
                : installedSubtitle(for: mod),
            subtitleStyle: isSkipped ? .primary : .secondary,
            icon: {
                SettingsRowSymbol(systemImage: isSkipped ? "exclamationmark.triangle" : "puzzlepiece.extension")
            },
            trailing: {
                SettingsActionsMenu(title: "Actions for \(mod.name)", help: "Mod Actions") {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([mod.directoryURL])
                    }
                    if let homepage = mod.homepage {
                        Button("Open Website") {
                            NSWorkspace.shared.open(homepage)
                        }
                    }
                    Divider()
                    Button("Move to Trash…", role: .destructive) {
                        modPendingRemoval = mod
                    }
                }

                Toggle(mod.name, isOn: Binding(
                    get: { mod.isEnabled },
                    set: { mods.setEnabled($0, for: mod) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .help(
                    !mod.isEnabled ? "Not loaded"
                        : isSkipped ? "Not loaded on Minecraft \(versionName ?? "")"
                        : "Loaded when Minecraft starts"
                )
            }
        )
    }

    private func installedSubtitle(for mod: InstalledMod) -> String {
        let libraries = mod.libraryNames.joined(separator: ", ")
        guard let version = mod.version else {
            return libraries
        }
        return "\(version) · \(libraries)"
    }

    @ViewBuilder
    private var catalogPlaceholder: some View {
        if mods.isLoadingCatalog {
            ProgressView()
                .controlSize(.small)
                .accessibilityLabel("Loading mods")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        } else if mods.didFailLoadingCatalog {
            HStack(spacing: 8) {
                Text("Could not load the mod list")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Retry") {
                    Task { await mods.loadCatalog(minecraftVersionName: model.selectedVersion?.versionName) }
                }
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        } else {
            SettingsEmptyRow(text: "No mods available for Apple Silicon")
        }
    }

    private func catalogRow(_ item: ModCatalogItem) -> some View {
        let warning = item.isCompatible ? nil
            : "Needs Minecraft \(item.minecraftRequirement ?? ""), installed \(model.selectedVersion?.versionName ?? "")"
        return SettingsRow(
            title: item.displayName,
            subtitle: warning ?? item.summary,
            subtitleStyle: warning == nil ? .secondary : .primary,
            icon: {
                SettingsRowSymbol(systemImage: warning == nil ? "arrow.down.circle" : "exclamationmark.triangle")
            },
            trailing: {
                if let homepage = item.homepage {
                    BorderlessButton(title: "Open \(item.displayName) Website", action: { NSWorkspace.shared.open(homepage) }) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                    }
                }
                catalogAction(for: item)
            }
        )
        .help(item.summary)
    }

    @ViewBuilder
    private func catalogAction(for item: ModCatalogItem) -> some View {
        if mods.busyCatalogNames.contains(item.name) {
            ProgressView()
                .controlSize(.small)
        } else if let installed = mods.installedMod(for: item) {
            if installed.version == item.version {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .labeledHelp("Installed")
            } else {
                Button("Update") {
                    Task { await mods.install(item) }
                }
                .controlSize(.small)
                .help("Update to \(item.version)")
                .accessibilityLabel("Update \(item.displayName)")
            }
        } else {
            Button("Get") {
                if suppressModInstallWarning {
                    Task { await mods.install(item) }
                } else {
                    itemPendingInstall = item
                }
            }
            .controlSize(.small)
            .help("Install \(item.displayName) \(item.version)")
            .accessibilityLabel("Get \(item.displayName)")
        }
    }
}
