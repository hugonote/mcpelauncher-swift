import Foundation
import XCTest
@testable import MinecraftBedrockLauncherCore

final class ModManagerTests: XCTestCase {
    func testInstalledLibraryIsEnabledUntilSwitchedOffAndKeepsThatStateAcrossReinstall() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let manager = ModManager(paths: paths)
        let libraryURL = try makeLibrary(named: "libzoom.so", machine: 183, in: temp.url)

        let installed = try manager.install(from: libraryURL)

        XCTAssertEqual(installed.name, "zoom")
        XCTAssertEqual(installed.libraryNames, ["libzoom.so"])
        XCTAssertEqual(manager.enabledModDirectories(minecraftVersionName: "1.26.45.1"), [installed.directoryURL])

        try manager.setEnabled(false, for: installed)
        XCTAssertEqual(manager.enabledModDirectories(minecraftVersionName: "1.26.45.1"), [])

        let reinstalled = try manager.install(from: libraryURL)
        XCTAssertFalse(reinstalled.isEnabled)
        XCTAssertEqual(manager.installedMods().count, 1)
    }

    func testEnabledModIsLeftOutOnMinecraftVersionsItDoesNotSupport() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let manager = ModManager(paths: paths)
        let zoom = try manager.install(
            from: try makeLibrary(named: "libzoom.so", machine: 183, in: temp.url),
            catalogItem: ModCatalogItem(
                name: "mcpelauncher-zoom",
                summary: "Adds zoom.",
                version: "1.1",
                assetURL: URL(string: "https://example.com/zoom.zip")!,
                minecraftRequirement: "> 1.20.999"
            )
        )
        let addedFromFile = try manager.install(from: try makeLibrary(named: "liblocal.so", machine: 183, in: temp.url))
        let limit = try manager.install(
            from: try makeLibrary(named: "liblimit.so", machine: 183, in: temp.url),
            catalogItem: ModCatalogItem(
                name: "build-limit-changer",
                summary: "Changes the build limit.",
                version: "0.0.6",
                assetURL: URL(string: "https://example.com/limit.so")!,
                minecraftRequirement: ">= 1.21.120"
            )
        )

        XCTAssertEqual(
            Set(manager.enabledModDirectories(minecraftVersionName: "1.26.66.1")),
            [zoom.directoryURL, addedFromFile.directoryURL, limit.directoryURL]
        )
        XCTAssertEqual(
            Set(manager.enabledModDirectories(minecraftVersionName: "1.21.120.4")),
            [zoom.directoryURL, addedFromFile.directoryURL, limit.directoryURL]
        )
        XCTAssertEqual(
            Set(manager.enabledModDirectories(minecraftVersionName: "1.21.114.1")),
            [zoom.directoryURL, addedFromFile.directoryURL]
        )
        XCTAssertEqual(manager.enabledModDirectories(minecraftVersionName: "1.19.11.01"), [addedFromFile.directoryURL])
        XCTAssertTrue(manager.installedMods().allSatisfy(\.isEnabled))
    }

    func testInstallRejectsLibraryBuiltForAnotherArchitecture() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let libraryURL = try makeLibrary(named: "libfullbright.so", machine: 62, in: temp.url)

        XCTAssertThrowsError(try ModManager(paths: paths).install(from: libraryURL)) { error in
            XCTAssertTrue(error.localizedDescription.contains("arm64-v8a"))
        }
        XCTAssertEqual(ModManager(paths: paths).installedMods(), [])
    }

    func testArchiveInstallUsesFolderThatHoldsTheAppleSiliconLibrary() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true))
        let sourceURL = temp.url.appendingPathComponent("archive", isDirectory: true)
        let nestedURL = sourceURL.appendingPathComponent("snaplook/arm64-v8a", isDirectory: true)
        try FileManager.default.createDirectory(at: nestedURL, withIntermediateDirectories: true)
        _ = try makeLibrary(named: "libsnaplook.so", machine: 183, in: nestedURL)
        try Data("notice".utf8).write(to: nestedURL.appendingPathComponent("NOTICE.txt", isDirectory: false))
        let archiveURL = temp.url.appendingPathComponent("snaplook.zip", isDirectory: false)
        let zip = try FoundationProcessRunner().run(
            executableURL: URL(fileURLWithPath: "/usr/bin/ditto"),
            arguments: ["-c", "-k", sourceURL.path, archiveURL.path]
        )
        XCTAssertEqual(zip.status, 0, zip.stderrString)
        let item = ModCatalogItem(
            name: "mcpelauncher-snaplook",
            summary: "Adds snaplook.",
            version: "1.0.1",
            assetURL: URL(string: "https://example.com/snaplook.zip")!,
            minecraftRequirement: "> 1.20.999"
        )

        let installed = try ModManager(paths: paths).install(from: archiveURL, catalogItem: item)

        XCTAssertEqual(installed.name, "Snaplook")
        XCTAssertEqual(installed.catalogName, "mcpelauncher-snaplook")
        XCTAssertEqual(installed.version, "1.0.1")
        XCTAssertEqual(installed.libraryNames, ["libsnaplook.so"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: installed.directoryURL.appendingPathComponent("NOTICE.txt").path))
    }

    func testCatalogOffersAppleSiliconBuildMatchingInstalledMinecraft() throws {
        let data = Data("""
        [
          {"name": "mcpelauncher-updates", "description": "patch", "url": "https://example.com", "image": "",
           "versions": [{"version": "1", "assets": {"arm64-v8a": "https://example.com/updates.zip"}}]},
          {"name": "mcpelauncher-nohurtcam", "description": "No hurt cam", "url": "https://example.com/nohurtcam", "image": "",
           "versions": [
             {"version": "1.0", "assets": {"arm64-v8a": "https://example.com/v1.zip"}, "minecraft": "> 1.18.10"},
             {"version": "2.0", "assets": {"arm64-v8a": "https://example.com/v2.zip"}, "minecraft": "> 1.20.49"}
           ]},
          {"name": "mcpelauncher-cheatlesstweaks", "description": "Intel only", "url": "https://example.com", "image": "",
           "versions": [{"version": "1.0.1", "assets": {"x86_64": "https://example.com/intel.so"}}]},
          {"name": "mcpelauncher-plainhttp", "description": "No secure link", "url": "https://example.com", "image": "",
           "versions": [{"version": "1.0", "assets": {"arm64-v8a": "http://example.com/plain.so"}}]}
        ]
        """.utf8)

        let entries = try JSONDecoder().decode([ModDBEntry].self, from: data)

        let current = ModCatalog.items(from: entries, minecraftVersionName: "1.26.45.1")
        let legacy = ModCatalog.items(from: entries, minecraftVersionName: "1.19.0.5")
        let ancient = ModCatalog.items(from: entries, minecraftVersionName: "1.16.0.2")

        XCTAssertEqual(current.map(\.name), ["mcpelauncher-nohurtcam"])
        XCTAssertEqual(current.first?.version, "2.0")
        XCTAssertEqual(current.first?.displayName, "Nohurtcam")
        XCTAssertEqual(legacy.first?.version, "1.0")
        XCTAssertEqual(legacy.first?.isCompatible, true)
        XCTAssertEqual(ancient.first?.version, "2.0")
        XCTAssertEqual(ancient.first?.isCompatible, false)
        XCTAssertEqual(current.first?.homepage, URL(string: "https://example.com/nohurtcam"))
    }

    private func makeLibrary(named name: String, machine: UInt8, in directoryURL: URL) throws -> URL {
        var header: [UInt8] = [0x7F, 0x45, 0x4C, 0x46, 2, 1, 1, 0]
        header += [UInt8](repeating: 0, count: 8)
        header += [3, 0, machine, 0]
        let url = directoryURL.appendingPathComponent(name, isDirectory: false)
        try Data(header).write(to: url)
        return url
    }
}
