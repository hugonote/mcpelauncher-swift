import Foundation

public struct MinecraftWorld: Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var directoryURL: URL
    public var modifiedAt: Date?
    public var sizeBytes: Int64
    public var iconURL: URL?
}

public struct WorldBackup: Equatable, Identifiable, Sendable {
    public var id: String { fileURL.path }

    public var worldID: String
    public var worldName: String
    public var fileURL: URL
    public var createdAt: Date
    public var sizeBytes: Int64
    public var isAutomatic: Bool
}

public enum WorldRestoreMode: Sendable {
    case replaceExisting
    case asCopy
}

public enum LaunchWorldBackup: Sendable {
    case none, changed, all

    public init(versionCode: Int, lastLaunchedVersionCode: Int, automatic: Bool) {
        if versionCode < lastLaunchedVersionCode {
            self = .all
        } else {
            self = automatic ? .changed : .none
        }
    }
}

public struct WorldBackupManager: @unchecked Sendable {
    public static let defaultAutomaticBackupLimit = 5
    static let infoFileName = "info.json"
    private static let automaticSuffix = "-auto"

    private let paths: AppPaths
    private let fileManager: FileManager
    private let processRunner: ProcessRunning

    public init(
        paths: AppPaths,
        fileManager: FileManager = .default,
        processRunner: ProcessRunning = FoundationProcessRunner()
    ) {
        self.paths = paths
        self.fileManager = fileManager
        self.processRunner = processRunner
    }

    public func worlds() -> [MinecraftWorld] {
        fileManager.subdirectories(of: paths.minecraftWorldsURL)
            .compactMap(world(at:))
            .sorted { ($0.modifiedAt ?? .distantPast) > ($1.modifiedAt ?? .distantPast) }
    }

    public func backups() -> [WorldBackup] {
        fileManager.subdirectories(of: paths.worldBackupsURL)
            .flatMap(backups(in:))
            .sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    public func backUp(_ world: MinecraftWorld, isAutomatic: Bool = false, date: Date = Date()) throws -> WorldBackup {
        guard fileManager.isMinecraftWorld(at: world.directoryURL) else {
            throw LauncherError.worldBackupFailed("\(world.name) no longer exists.")
        }

        let directoryURL = paths.worldBackupsURL.appendingPathComponent(world.id, isDirectory: true)
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try JSONEncoder().encode(WorldBackupInfo(worldName: world.name)).write(
            to: directoryURL.appendingPathComponent(Self.infoFileName, isDirectory: false),
            options: [.atomic]
        )

        let fileURL = firstFreeURL(
            in: directoryURL,
            name: Self.timestampFormatter.string(from: date) + (isAutomatic ? Self.automaticSuffix : ""),
            pathExtension: ".mcworld"
        )
        try archive(world, to: fileURL)

        guard let backup = backup(at: fileURL, worldID: world.id, worldName: world.name) else {
            throw LauncherError.worldBackupFailed("The backup of \(world.name) could not be read back.")
        }
        return backup
    }

    @discardableResult
    public func backUpBeforeLaunch(
        _ policy: LaunchWorldBackup,
        keepingAutomatic limit: Int = Self.defaultAutomaticBackupLimit,
        date: Date = Date()
    ) throws -> [WorldBackup] {
        guard policy != .none else { return [] }
        let directories: [URL]
        do {
            directories = try fileManager.contentsOfDirectory(
                at: paths.minecraftWorldsURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
        let existing = Dictionary(grouping: policy == .changed ? backups() : [], by: \.worldID)
        var created: [WorldBackup] = []
        for directory in directories {
            guard try directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else { continue }
            do {
                _ = try fileManager.attributesOfItem(atPath: directory.appendingPathComponent("level.dat").path)
            } catch CocoaError.fileReadNoSuchFile {
                continue
            }
            guard let world = world(at: directory) else {
                throw LauncherError.worldBackupFailed("Could not read \(directory.lastPathComponent).")
            }
            if let newest = existing[world.id]?.first,
               let modifiedAt = world.modifiedAt,
               modifiedAt.timeIntervalSince1970.rounded(.down) <= newest.createdAt.timeIntervalSince1970 {
                continue
            }
            let backup = try backUp(world, isAutomatic: true, date: date)
            created.append(backup)
            pruneAutomaticBackups(after: backup, keeping: limit)
        }
        return created
    }

    public func export(_ world: MinecraftWorld, to fileURL: URL) throws {
        guard fileManager.isMinecraftWorld(at: world.directoryURL) else {
            throw LauncherError.worldBackupFailed("\(world.name) no longer exists.")
        }
        try archive(world, to: fileURL)
    }

    public func delete(_ world: MinecraftWorld) throws {
        try fileManager.trashItem(at: world.directoryURL, resultingItemURL: nil)
        try deleteBackups(forWorldID: world.id)
    }

    public func deleteBackups(forWorldID worldID: String) throws {
        let directoryURL = paths.worldBackupsURL.appendingPathComponent(worldID, isDirectory: true)
        if fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.trashItem(at: directoryURL, resultingItemURL: nil)
        }
    }

    public func delete(_ backup: WorldBackup) throws {
        if fileManager.fileExists(atPath: backup.fileURL.path) {
            try fileManager.trashItem(at: backup.fileURL, resultingItemURL: nil)
        }
        let directoryURL = backup.fileURL.deletingLastPathComponent()
        if backups(in: directoryURL).isEmpty {
            try? fileManager.removeItem(at: directoryURL)
        }
    }

    @discardableResult
    public func restore(_ backup: WorldBackup, mode: WorldRestoreMode, date: Date = Date()) throws -> URL {
        let workURL = paths.worldBackupsURL.appendingPathComponent(".restore-\(UUID().uuidString)", isDirectory: true)
        let extractURL = workURL.appendingPathComponent("extract", isDirectory: true)
        try fileManager.createDirectory(at: extractURL, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workURL) }

        if let failure = try processRunner.runDitto(["-x", "-k", backup.fileURL.path, extractURL.path]) {
            throw LauncherError.worldBackupFailed(failure)
        }
        guard fileManager.isMinecraftWorld(at: extractURL) else {
            throw LauncherError.worldBackupFailed("\(backup.fileURL.lastPathComponent) does not contain a world.")
        }

        try fileManager.createDirectory(at: paths.minecraftWorldsURL, withIntermediateDirectories: true)
        let originalURL = paths.minecraftWorldsURL.appendingPathComponent(backup.worldID, isDirectory: true)

        switch mode {
        case .asCopy:
            let destinationURL = firstFreeURL(in: paths.minecraftWorldsURL, name: "\(backup.worldID)-restored")
            try? Data("\(backup.worldName) (Restored)".utf8).write(
                to: extractURL.appendingPathComponent("levelname.txt", isDirectory: false),
                options: [.atomic]
            )
            try fileManager.moveItem(at: extractURL, to: destinationURL)
            return destinationURL
        case .replaceExisting:
            guard fileManager.fileExists(atPath: originalURL.path) else {
                try fileManager.moveItem(at: extractURL, to: originalURL)
                return originalURL
            }
            if let current = world(at: originalURL) {
                try backUp(current, isAutomatic: true, date: date)
            }
            let previousURL = workURL.appendingPathComponent("previous", isDirectory: true)
            try fileManager.moveItem(at: originalURL, to: previousURL)
            do {
                try fileManager.moveItem(at: extractURL, to: originalURL)
            } catch {
                try? fileManager.moveItem(at: previousURL, to: originalURL)
                throw error
            }
            return originalURL
        }
    }

    private func archive(_ world: MinecraftWorld, to fileURL: URL) throws {
        let partialURL = fileURL.deletingLastPathComponent()
            .appendingPathComponent(".\(fileURL.lastPathComponent).partial", isDirectory: false)
        try? fileManager.removeItem(at: partialURL)
        defer { try? fileManager.removeItem(at: partialURL) }

        if let failure = try processRunner.runDitto(
            ["-c", "-k", "--norsrc", "--noextattr", "--noqtn", world.directoryURL.path, partialURL.path]
        ) {
            throw LauncherError.worldBackupFailed(failure)
        }
        try fileManager.removeItemIfPresent(at: fileURL)
        try fileManager.moveItem(at: partialURL, to: fileURL)
    }

    private func world(at directoryURL: URL) -> MinecraftWorld? {
        guard fileManager.isMinecraftWorld(at: directoryURL) else {
            return nil
        }
        let iconURL = directoryURL.appendingPathComponent("world_icon.jpeg", isDirectory: false)

        var sizeBytes: Int64 = 0
        var modifiedAt: Date?
        if let enumerator = fileManager.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        ) {
            for case let fileURL as URL in enumerator {
                guard let values = try? fileURL.resourceValues(
                    forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
                ), values.isRegularFile == true else {
                    continue
                }
                sizeBytes += Int64(values.fileSize ?? 0)
                if let modified = values.contentModificationDate, modified > (modifiedAt ?? .distantPast) {
                    modifiedAt = modified
                }
            }
        }

        return MinecraftWorld(
            id: directoryURL.lastPathComponent,
            name: fileManager.minecraftWorldName(at: directoryURL),
            directoryURL: directoryURL,
            modifiedAt: modifiedAt,
            sizeBytes: sizeBytes,
            iconURL: fileManager.fileExists(atPath: iconURL.path) ? iconURL : nil
        )
    }

    private func backups(in directoryURL: URL) -> [WorldBackup] {
        let infoURL = directoryURL.appendingPathComponent(Self.infoFileName, isDirectory: false)
        let info = WorldBackupInfo.readJSON(at: infoURL)
        let worldID = directoryURL.lastPathComponent
        let contents = (try? fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.fileSizeKey, .creationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return contents.compactMap {
            backup(at: $0, worldID: worldID, worldName: info?.worldName ?? worldID)
        }
    }

    private func backup(at fileURL: URL, worldID: String, worldName: String) -> WorldBackup? {
        guard fileURL.pathExtension.lowercased() == "mcworld" else {
            return nil
        }
        let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
        var stem = fileURL.deletingPathExtension().lastPathComponent
        let isAutomatic = stem.contains(Self.automaticSuffix)
        if let range = stem.range(of: Self.automaticSuffix) {
            stem = String(stem[..<range.lowerBound])
        }
        let createdAt = Self.timestampFormatter.date(from: String(stem.prefix(15)))
            ?? values?.creationDate
            ?? .distantPast
        return WorldBackup(
            worldID: worldID,
            worldName: worldName,
            fileURL: fileURL,
            createdAt: createdAt,
            sizeBytes: Int64(values?.fileSize ?? 0),
            isAutomatic: isAutomatic
        )
    }

    private func pruneAutomaticBackups(after newest: WorldBackup, keeping limit: Int) {
        let directoryURL = newest.fileURL.deletingLastPathComponent()
        let automatic = backups(in: directoryURL)
            .filter { $0.isAutomatic && $0.fileURL.lastPathComponent != newest.fileURL.lastPathComponent }
            .sorted { $0.createdAt > $1.createdAt }
        for backup in automatic.dropFirst(max(limit, 1) - 1) {
            try? fileManager.removeItem(at: backup.fileURL)
        }
    }

    private func firstFreeURL(in directoryURL: URL, name: String, pathExtension: String = "") -> URL {
        var candidate = directoryURL.appendingPathComponent(name + pathExtension)
        var index = 2
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = directoryURL.appendingPathComponent("\(name)-\(index)\(pathExtension)")
            index += 1
        }
        return candidate
    }

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd'T'HHmmss"
        return formatter
    }()
}

private struct WorldBackupInfo: Codable {
    var worldName: String
}
