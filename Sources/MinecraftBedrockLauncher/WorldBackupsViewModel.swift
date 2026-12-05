import Foundation
import MinecraftBedrockLauncherCore

struct WorldBackupGroup: Identifiable, Equatable {
    var id: String
    var name: String
    var world: MinecraftWorld?
    var backups: [WorldBackup]
}

@MainActor
final class WorldBackupsViewModel: ObservableObject {
    @Published var groups: [WorldBackupGroup] = []
    @Published var busyWorldIDs: Set<String> = []
    @Published var alert: ContentImportAlertResult?

    let backupsFolderURL: URL
    private let manager: WorldBackupManager

    init(paths: AppPaths) {
        backupsFolderURL = paths.worldBackupsURL
        manager = WorldBackupManager(paths: paths)
        groups = Self.groups(worlds: manager.worlds(), backups: manager.backups())
    }

    var isBusy: Bool {
        !busyWorldIDs.isEmpty
    }

    func reload() async {
        let manager = manager
        groups = await Task.detached(priority: .userInitiated) {
            Self.groups(worlds: manager.worlds(), backups: manager.backups())
        }.value
    }

    func backUp(_ world: MinecraftWorld) async {
        await perform(on: [world.id], failureTitle: "Could Not Back Up World") { manager in
            try manager.backUp(world)
        }
    }

    func backUpAll() async {
        let worlds = groups.compactMap(\.world)
        await perform(on: worlds.map(\.id), failureTitle: "Could Not Back Up Worlds") { manager in
            for world in worlds {
                try manager.backUp(world)
            }
        }
    }

    func restore(_ backup: WorldBackup, mode: WorldRestoreMode) async {
        await perform(on: [backup.worldID], failureTitle: "Could Not Restore World") { manager in
            try manager.restore(backup, mode: mode)
        }
    }

    func export(_ world: MinecraftWorld, to fileURL: URL) async {
        await perform(on: [world.id], failureTitle: "Could Not Export World") { manager in
            try manager.export(world, to: fileURL)
        }
    }

    func delete(_ world: MinecraftWorld) async {
        await perform(on: [world.id], failureTitle: "Could Not Delete World") { manager in
            try manager.delete(world)
        }
    }

    func deleteBackups(of group: WorldBackupGroup) async {
        await perform(on: [group.id], failureTitle: "Could Not Delete Backups") { manager in
            try manager.deleteBackups(forWorldID: group.id)
        }
    }

    func delete(_ backup: WorldBackup) async {
        await perform(on: [backup.worldID], failureTitle: "Could Not Delete Backup") { manager in
            try manager.delete(backup)
        }
    }

    private func perform(
        on worldIDs: [String],
        failureTitle: String,
        _ operation: @escaping @Sendable (WorldBackupManager) throws -> Void
    ) async {
        guard busyWorldIDs.isDisjoint(with: worldIDs) else {
            return
        }
        busyWorldIDs.formUnion(worldIDs)
        defer { busyWorldIDs.subtract(worldIDs) }
        let manager = manager
        do {
            try await runOffMain { try operation(manager) }
        } catch {
            var message = error.localizedDescription
            if case .worldBackupFailed(let reason)? = error as? LauncherError {
                message = reason
            }
            alert = ContentImportAlertResult(title: failureTitle, message: message)
        }
        await reload()
    }

    nonisolated private static func groups(worlds: [MinecraftWorld], backups: [WorldBackup]) -> [WorldBackupGroup] {
        let backupsByWorld = Dictionary(grouping: backups, by: \.worldID)
        let existing = worlds.map { world in
            WorldBackupGroup(id: world.id, name: world.name, world: world, backups: backupsByWorld[world.id] ?? [])
        }
        let existingIDs = Set(worlds.map(\.id))
        let removed = backupsByWorld
            .filter { !existingIDs.contains($0.key) }
            .map { worldID, backups in
                WorldBackupGroup(id: worldID, name: backups.first?.worldName ?? worldID, world: nil, backups: backups)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return existing + removed
    }
}
