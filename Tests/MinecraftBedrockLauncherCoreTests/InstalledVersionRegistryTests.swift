import Foundation
import XCTest
@testable import MinecraftBedrockLauncherCore

final class InstalledVersionRegistryTests: XCTestCase {
    func testAddKeepsOtherVersionsAndRemoveDeletesGameFiles() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        try paths.ensureDirectories()
        let registry = InstalledVersionRegistry(paths: paths)
        let older = try makeInstalledVersion(named: "1.26.45.1", code: 972604501, paths: paths)
        let newer = try makeInstalledVersion(named: "1.26.66.1", code: 972606601, paths: paths)

        try registry.add(older)
        try registry.add(newer)
        try registry.add(newer)

        XCTAssertEqual(Set(try registry.load().map(\.versionCode)), [972604501, 972606601])

        try registry.remove(older)

        XCTAssertEqual(try registry.load().map(\.versionCode), [972606601])
        XCTAssertFalse(FileManager.default.fileExists(atPath: older.installPath.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: newer.installPath.path))
    }

    private func makeInstalledVersion(named name: String, code: Int, paths: AppPaths) throws -> InstalledVersion {
        let installURL = paths.versionsURL.appendingPathComponent(name, isDirectory: true)
        let libraryURL = installURL.appendingPathComponent("lib/arm64-v8a", isDirectory: true)
        try FileManager.default.createDirectory(at: libraryURL, withIntermediateDirectories: true)
        try Data().write(to: installURL.appendingPathComponent("AndroidManifest.xml", isDirectory: false))
        try Data().write(to: libraryURL.appendingPathComponent("libminecraftpe.so", isDirectory: false))
        return InstalledVersion(versionName: name, versionCode: code, installPath: installURL)
    }
}
