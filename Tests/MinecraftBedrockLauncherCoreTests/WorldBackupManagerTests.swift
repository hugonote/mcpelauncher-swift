import Foundation
import XCTest
@testable import MinecraftBedrockLauncherCore

final class WorldBackupManagerTests: XCTestCase {
    func testRestoreReplacesWorldAfterSavingItsCurrentState() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let manager = WorldBackupManager(paths: paths)
        let worldURL = try makeWorld(id: "kJ9aZ2sBAAA=", name: "Survival", chunk: "before", paths: paths)
        let world = try XCTUnwrap(manager.worlds().first)
        XCTAssertEqual(world.name, "Survival")

        let backup = try manager.backUp(world, date: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertFalse(backup.isAutomatic)
        XCTAssertEqual(backup.worldName, "Survival")
        XCTAssertEqual(backup.createdAt, Date(timeIntervalSince1970: 1_800_000_000))

        try Data("after".utf8).write(to: worldURL.appendingPathComponent("db/000001.ldb", isDirectory: false))
        let restoredURL = try manager.restore(
            backup,
            mode: .replaceExisting,
            date: Date(timeIntervalSince1970: 1_800_000_100)
        )

        XCTAssertEqual(restoredURL.standardizedFileURL, worldURL.standardizedFileURL)
        XCTAssertEqual(try String(contentsOf: worldURL.appendingPathComponent("db/000001.ldb"), encoding: .utf8), "before")
        let backups = manager.backups()
        XCTAssertEqual(backups.map(\.isAutomatic), [true, false])

        try FileManager.default.removeItem(at: worldURL)
        try manager.restore(backups[0], mode: .replaceExisting)
        XCTAssertEqual(try String(contentsOf: worldURL.appendingPathComponent("db/000001.ldb"), encoding: .utf8), "after")
    }

    func testRestoreAsCopyLeavesCurrentWorldUntouched() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let manager = WorldBackupManager(paths: paths)
        let worldURL = try makeWorld(id: "world", name: "Creative", chunk: "original", paths: paths)
        let backup = try manager.backUp(try XCTUnwrap(manager.worlds().first))

        let copyURL = try manager.restore(backup, mode: .asCopy)

        XCTAssertNotEqual(copyURL.standardizedFileURL, worldURL.standardizedFileURL)
        XCTAssertEqual(Set(manager.worlds().map(\.name)), ["Creative", "Creative (Restored)"])
        XCTAssertEqual(manager.backups().count, 1)
    }

    func testAutomaticBackupSkipsUnchangedWorldsAndTrimsOldBackups() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let manager = WorldBackupManager(paths: paths)
        let worldURL = try makeWorld(id: "world", name: "Survival", chunk: "0", paths: paths)
        let chunkURL = worldURL.appendingPathComponent("db/000001.ldb", isDirectory: false)
        let start = Date(timeIntervalSince1970: 1_800_000_000)

        for step in 1...4 {
            let now = start.addingTimeInterval(TimeInterval(step * 100))
            try Data("\(step)".utf8).write(to: chunkURL)
            try touchWorld(at: worldURL, date: now.addingTimeInterval(-10))
            XCTAssertEqual(try manager.backUpChangedWorlds(keepingAutomatic: 2, date: now).count, 1)
        }
        XCTAssertEqual(try manager.backUpChangedWorlds(keepingAutomatic: 2, date: start.addingTimeInterval(500)), [])

        let backups = manager.backups()
        XCTAssertEqual(backups.count, 2)
        XCTAssertTrue(backups.allSatisfy(\.isAutomatic))
        XCTAssertEqual(backups.map(\.createdAt), [start.addingTimeInterval(400), start.addingTimeInterval(300)])
    }

    func testAutomaticPruningKeepsManualBackups() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let manager = WorldBackupManager(paths: paths)
        let worldURL = try makeWorld(id: "world", name: "Survival", chunk: "0", paths: paths)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        try manager.backUp(try XCTUnwrap(manager.worlds().first), date: start)

        for step in 1...3 {
            let now = start.addingTimeInterval(TimeInterval(step * 100))
            try touchWorld(at: worldURL, date: now.addingTimeInterval(-10))
            try manager.backUpChangedWorlds(keepingAutomatic: 1, date: now)
        }

        XCTAssertEqual(manager.backups().map(\.isAutomatic), [true, false])
    }

    func testExportReplacesTheChosenFileAndDeletesRemoveBackupsThenTheWorld() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let manager = WorldBackupManager(paths: paths, fileManager: NoTrashFileManager())
        try makeWorld(id: "world", name: "Survival", chunk: "0", paths: paths)
        let world = try XCTUnwrap(manager.worlds().first)

        let exportURL = temp.url.appendingPathComponent("Survival.mcworld", isDirectory: false)
        try Data("stale".utf8).write(to: exportURL)
        try manager.export(world, to: exportURL)
        XCTAssertEqual(try Data(contentsOf: exportURL).prefix(2), Data("PK".utf8))

        try manager.backUp(world)
        try manager.deleteBackups(forWorldID: world.id)
        XCTAssertEqual(manager.backups(), [])
        XCTAssertEqual(manager.worlds().map(\.id), ["world"])

        try manager.delete(try manager.backUp(world))
        XCTAssertEqual(manager.backups(), [])

        try manager.backUp(world)
        try manager.delete(world)
        XCTAssertEqual(manager.worlds(), [])
        XCTAssertEqual(manager.backups(), [])
    }

    @discardableResult
    private func makeWorld(id: String, name: String, chunk: String, paths: AppPaths) throws -> URL {
        let worldURL = paths.minecraftWorldsURL.appendingPathComponent(id, isDirectory: true)
        try FileManager.default.createDirectory(
            at: worldURL.appendingPathComponent("db", isDirectory: true),
            withIntermediateDirectories: true
        )
        try Data("level".utf8).write(to: worldURL.appendingPathComponent("level.dat", isDirectory: false))
        try Data(name.utf8).write(to: worldURL.appendingPathComponent("levelname.txt", isDirectory: false))
        try Data(chunk.utf8).write(to: worldURL.appendingPathComponent("db/000001.ldb", isDirectory: false))
        return worldURL
    }

    private func touchWorld(at worldURL: URL, date: Date) throws {
        for name in ["level.dat", "levelname.txt", "db/000001.ldb"] {
            try FileManager.default.setAttributes(
                [.modificationDate: date],
                ofItemAtPath: worldURL.appendingPathComponent(name, isDirectory: false).path
            )
        }
    }
}

private final class NoTrashFileManager: FileManager {
    override func trashItem(at url: URL, resultingItemURL outResultingURL: AutoreleasingUnsafeMutablePointer<NSURL?>?) throws {
        try removeItem(at: url)
    }
}
