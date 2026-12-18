import AppKit
import MinecraftBedrockLauncherCore
import SwiftUI
import UniformTypeIdentifiers

struct WorldsSettingsView: View {
    @ObservedObject var model: LauncherViewModel
    @StateObject private var worlds: WorldBackupsViewModel
    @Environment(\.dismiss) private var dismiss

    @AppStorage(LauncherPreferences.automaticallyBackUpWorldsKey)
    private var automaticallyBackUpWorlds = false

    @State private var backupPendingRestore: WorldBackup?
    @State private var backupPendingDeletion: WorldBackup?
    @State private var worldPendingDeletion: MinecraftWorld?
    @State private var groupPendingBackupsDeletion: WorldBackupGroup?
    @State private var isShowingImporter = false

    private static let worldContentTypes = [UTType(filenameExtension: "mcworld")].compactMap { $0 }

    init(model: LauncherViewModel) {
        self.model = model
        _worlds = StateObject(wrappedValue: WorldBackupsViewModel(paths: model.paths))
    }

    var body: some View {
        SettingsScrollPane {
            VStack(alignment: .leading, spacing: 18) {
                SettingsSection(title: "Backups") {
                    SettingsFolderButton(title: "Show Backups Folder", url: worlds.backupsFolderURL)
                } content: {
                    ToggleRow(
                        title: "Back Up Automatically",
                        subtitle: "Back up changed worlds before launch. Downgrades always back up all worlds. Keeps \(WorldBackupManager.defaultAutomaticBackupLimit) automatic backups per world.",
                        systemImage: "clock.arrow.circlepath",
                        isOn: $automaticallyBackUpWorlds
                    )
                }

                let existing = worlds.groups.filter { $0.world != nil }
                SettingsSection(title: "Worlds") {
                    SettingsFolderButton(title: "Show Worlds Folder", url: model.paths.minecraftWorldsURL)

                    Button("Import…") {
                        isShowingImporter = true
                    }
                    .controlSize(.small)
                    .disabled(model.isImportingContent)

                    Button("Back Up All") {
                        Task { await worlds.backUpAll() }
                    }
                    .controlSize(.small)
                    .disabled(existing.isEmpty || worlds.isBusy || model.isBackingUpWorlds)
                } content: {
                    if existing.isEmpty {
                        SettingsEmptyRow(text: "No worlds yet\nWorlds you create in Minecraft or import appear here")
                    }
                    DividedForEach(items: existing) { group in
                        groupRows(group)
                    }
                }

                let removed = worlds.groups.filter { $0.world == nil }
                if !removed.isEmpty {
                    SettingsSection(title: "Backups of Deleted Worlds") {
                        DividedForEach(items: removed) { group in
                            groupRows(group)
                        }
                    }
                }
            }
        }
        .dismissesOnEscape(dismiss)
        .onChange(of: model.isBackingUpWorlds || model.isImportingContent) { _, isBusy in
            if !isBusy {
                Task { await worlds.reload() }
            }
        }
        .confirmationDialog(
            "Restore \(backupPendingRestore?.worldName ?? "world")?",
            isPresented: isPresenting($backupPendingRestore),
            presenting: backupPendingRestore
        ) { backup in
            Button("Replace Current World", role: .destructive) {
                Task { await worlds.restore(backup, mode: .replaceExisting) }
            }
            Button("Restore as Copy") {
                Task { await worlds.restore(backup, mode: .asCopy) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { backup in
            Text("Replacing puts the world back to \(SettingsFormat.date(backup.createdAt)). Its current state is backed up first.")
        }
        .confirmationDialog(
            "Move this backup to the Trash?",
            isPresented: isPresenting($backupPendingDeletion),
            presenting: backupPendingDeletion
        ) { backup in
            Button("Move to Trash", role: .destructive) {
                Task { await worlds.delete(backup) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { backup in
            Text("The backup of \(backup.worldName) from \(SettingsFormat.date(backup.createdAt)) will be moved to the Trash.")
        }
        .confirmationDialog(
            "Move \(worldPendingDeletion?.name ?? "world") to the Trash?",
            isPresented: isPresenting($worldPendingDeletion),
            presenting: worldPendingDeletion
        ) { world in
            Button("Move to Trash", role: .destructive) {
                Task { await worlds.delete(world) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { world in
            let hasBackups = worlds.groups.contains { $0.id == world.id && !$0.backups.isEmpty }
            Text(hasBackups
                ? "The world and its backups will be moved to the Trash."
                : "The world will be moved to the Trash.")
        }
        .confirmationDialog(
            "Move all backups of \(groupPendingBackupsDeletion?.name ?? "world") to the Trash?",
            isPresented: isPresenting($groupPendingBackupsDeletion),
            presenting: groupPendingBackupsDeletion
        ) { group in
            Button("Move to Trash", role: .destructive) {
                Task { await worlds.deleteBackups(of: group) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The backups will be moved to the Trash.")
        }
        .fileImporter(
            isPresented: $isShowingImporter,
            allowedContentTypes: Self.worldContentTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                Task {
                    if let result = await model.importContentFiles(urls), !result.isCleanSuccess {
                        worlds.alert = result
                    }
                }
            case .failure(let error):
                worlds.alert = ContentImportAlertResult(
                    title: "Could Not Open World Files",
                    message: error.localizedDescription
                )
            }
        }
        .alert(worlds.alert?.title ?? "", isPresented: isPresenting($worlds.alert)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(worlds.alert?.message ?? "")
        }
    }

    @ViewBuilder
    private func groupRows(_ group: WorldBackupGroup) -> some View {
        SettingsRow(
            title: group.name,
            subtitle: groupSubtitle(group),
            icon: { SettingsRowImage(url: group.world?.iconURL, systemImage: "globe") },
            trailing: {
                if worlds.busyWorldIDs.contains(group.id) {
                    ProgressView()
                        .controlSize(.small)
                } else if let world = group.world {
                    Button("Back Up") {
                        Task { await worlds.backUp(world) }
                    }
                    .controlSize(.small)
                    .disabled(model.isBackingUpWorlds)
                    .accessibilityLabel("Back Up \(world.name)")

                    SettingsActionsMenu(title: "Actions for \(world.name)", help: "World Actions") {
                        Button("Export…") {
                            export(world)
                        }
                        Button("Show in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([world.directoryURL])
                        }
                        Divider()
                        if !group.backups.isEmpty {
                            Button("Move All Backups to Trash…", role: .destructive) {
                                groupPendingBackupsDeletion = group
                            }
                        }
                        Button("Move World to Trash…", role: .destructive) {
                            worldPendingDeletion = world
                        }
                    }
                } else {
                    BorderlessButton("Move All Backups of \(group.name) to Trash", systemImage: "trash") {
                        groupPendingBackupsDeletion = group
                    }
                    .foregroundStyle(.secondary)
                }
            }
        )
        ForEach(group.backups) { backup in
            backupRow(backup, worldExists: group.world != nil)
        }
    }

    private func backupRow(_ backup: WorldBackup, worldExists: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: backup.isAutomatic ? "clock.arrow.circlepath" : "archivebox")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .frame(width: 14)
                .accessibilityHidden(true)
            Text(backupTitle(backup))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            SettingsActionsMenu(title: "Actions for backup from \(SettingsFormat.date(backup.createdAt))", help: "Backup Actions") {
                Button(worldExists ? "Restore…" : "Restore") {
                    if worldExists {
                        backupPendingRestore = backup
                    } else {
                        Task { await worlds.restore(backup, mode: .replaceExisting) }
                    }
                }
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([backup.fileURL])
                }
                Divider()
                Button("Move Backup to Trash…", role: .destructive) {
                    backupPendingDeletion = backup
                }
            }
            .disabled(worlds.busyWorldIDs.contains(backup.worldID))
        }
        .padding(.leading, 42)
        .padding(.trailing, 10)
        .padding(.bottom, 7)
    }

    private func export(_ world: MinecraftWorld) {
        Task {
            let panel = NSSavePanel()
            panel.allowedContentTypes = Self.worldContentTypes
            panel.nameFieldStringValue = world.name.replacingOccurrences(of: "/", with: "-") + ".mcworld"
            guard panel.runModal() == .OK, let url = panel.url else {
                return
            }
            await worlds.export(world, to: url)
        }
    }

    private func groupSubtitle(_ group: WorldBackupGroup) -> String {
        var parts: [String] = []
        if let world = group.world {
            parts.append(SettingsFormat.bytes(world.sizeBytes))
            if let modifiedAt = world.modifiedAt {
                parts.append("Saved \(modifiedAt.formatted(.relative(presentation: .named)))")
            }
        } else {
            parts.append(group.backups.count == 1 ? "1 backup" : "\(group.backups.count) backups")
        }
        return parts.joined(separator: " · ")
    }

    private func backupTitle(_ backup: WorldBackup) -> String {
        var parts = [SettingsFormat.date(backup.createdAt), SettingsFormat.bytes(backup.sizeBytes)]
        if backup.isAutomatic {
            parts.append("Automatic")
        }
        return parts.joined(separator: " · ")
    }
}
