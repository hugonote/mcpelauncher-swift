import Foundation
import XCTest
@testable import MinecraftBedrockLauncherCore

final class ContentPackImporterTests: XCTestCase {
    func testCompatibilityCheckReadsOnlyManifestsAndImportStillCopiesWholePack() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("data", isDirectory: true))
        let installed = InstalledVersion(versionName: "1.21.0.3", versionCode: 1, installPath: temp.url)

        let packURL = temp.url.appendingPathComponent("Cool Pack", isDirectory: true)
        let texturesURL = packURL.appendingPathComponent("textures", isDirectory: true)
        try FileManager.default.createDirectory(at: texturesURL, withIntermediateDirectories: true)
        try Data("png".utf8).write(to: texturesURL.appendingPathComponent("stone.png", isDirectory: false))
        let dialogueURL = packURL.appendingPathComponent("dialogue", isDirectory: true)
        try FileManager.default.createDirectory(at: dialogueURL, withIntermediateDirectories: true)
        try Data(#"{"format_version": "1.17", "minecraft:npc_dialogue": {"scenes": []}}"#.utf8)
            .write(to: dialogueURL.appendingPathComponent("manifest.json", isDirectory: false))
        try Data("""
        {
          "header": {"name": "Cool Pack", "uuid": "11111111-2222-3333-4444-555555555555", "min_engine_version": [1, 26, 0]},
          "modules": [{"type": "resources"}]
        }
        """.utf8).write(to: packURL.appendingPathComponent("manifest.json", isDirectory: false))
        let packArchiveURL = temp.url.appendingPathComponent("Cool Pack [v2].mcpack", isDirectory: false)
        try archive(packURL, to: packArchiveURL, keepingParent: true)

        let worldURL = temp.url.appendingPathComponent("World", isDirectory: true)
        try FileManager.default.createDirectory(at: worldURL, withIntermediateDirectories: true)
        try Data("level".utf8).write(to: worldURL.appendingPathComponent("level.dat", isDirectory: false))
        try Data("chunks".utf8).write(to: worldURL.appendingPathComponent("000001.ldb", isDirectory: false))
        let worldArchiveURL = temp.url.appendingPathComponent("World.mcworld", isDirectory: false)
        try archive(worldURL, to: worldArchiveURL, keepingParent: false)

        let runner = RecordingProcessRunner()
        let importer = ContentPackImporter(processRunner: runner)

        let warnings = try importer.compatibilityWarnings(from: packArchiveURL, paths: paths, installedVersion: installed)
        XCTAssertEqual(warnings, [
            ContentPackCompatibilityWarning(contentName: "Cool Pack", requiredVersion: "1.26.0", installedVersion: "1.21.0.3")
        ])
        XCTAssertEqual(
            try importer.compatibilityWarnings(from: worldArchiveURL, paths: paths, installedVersion: installed),
            []
        )
        XCTAssertEqual(runner.tools, ["unzip", "unzip"])

        let results = try importer.importContent(from: packArchiveURL, paths: paths, installedVersion: installed)
        XCTAssertEqual(results.map(\.kind), [.resourcePack])
        XCTAssertTrue(FileManager.default.fileExists(
            atPath: paths.minecraftMojangURL.appendingPathComponent("resource_packs/Cool Pack/textures/stone.png").path
        ))
    }

    func testWorldArchiveGoesToWorldsAndTemplateArchiveToWorldTemplates() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("data", isDirectory: true))
        let worldURL = temp.url.appendingPathComponent("World", isDirectory: true)
        try FileManager.default.createDirectory(at: worldURL, withIntermediateDirectories: true)
        try Data("level".utf8).write(to: worldURL.appendingPathComponent("level.dat", isDirectory: false))
        try Data("Castle".utf8).write(to: worldURL.appendingPathComponent("levelname.txt", isDirectory: false))

        let cases: [(String, ContentPackImportResult.Kind, String)] = [
            ("mcworld", .world, "minecraftWorlds"),
            ("mctemplate", .worldTemplate, "world_templates")
        ]
        for (fileExtension, kind, folder) in cases {
            let archiveURL = temp.url.appendingPathComponent("Castle.\(fileExtension)", isDirectory: false)
            try archive(worldURL, to: archiveURL, keepingParent: false)

            let results = try ContentPackImporter().importContent(from: archiveURL, paths: paths)

            XCTAssertEqual(results.map(\.kind), [kind])
            XCTAssertTrue(FileManager.default.fileExists(
                atPath: paths.minecraftMojangURL.appendingPathComponent("\(folder)/Castle/level.dat").path
            ))
        }
    }

    func testAddonHoldingPackAndWorldFilesImportsEachOfThem() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("data", isDirectory: true))
        let installed = InstalledVersion(versionName: "1.21.0.3", versionCode: 1, installPath: temp.url)
        let addonURL = temp.url.appendingPathComponent("addon", isDirectory: true)
        try FileManager.default.createDirectory(at: addonURL, withIntermediateDirectories: true)

        for (name, type, engine) in [("BP", "data", "[1, 26, 0]"), ("RP", "resources", "[1, 20, 0]")] {
            let packURL = temp.url.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: packURL, withIntermediateDirectories: true)
            try Data(#"{"header": {"name": "\#(name)", "uuid": "\#(name)", "min_engine_version": \#(engine)}, "modules": [{"type": "\#(type)"}]}"#.utf8)
                .write(to: packURL.appendingPathComponent("manifest.json", isDirectory: false))
            try archive(packURL, to: addonURL.appendingPathComponent("\(name).mcpack"), keepingParent: false)
        }
        let worldURL = temp.url.appendingPathComponent("World", isDirectory: true)
        try FileManager.default.createDirectory(at: worldURL, withIntermediateDirectories: true)
        try Data("level".utf8).write(to: worldURL.appendingPathComponent("level.dat", isDirectory: false))
        try Data("Castle".utf8).write(to: worldURL.appendingPathComponent("levelname.txt", isDirectory: false))
        try archive(worldURL, to: addonURL.appendingPathComponent("Castle.mcworld"), keepingParent: false)
        let archiveURL = temp.url.appendingPathComponent("Bundle.mcaddon", isDirectory: false)
        try archive(addonURL, to: archiveURL, keepingParent: false)

        let importer = ContentPackImporter()
        XCTAssertEqual(
            try importer.compatibilityWarnings(from: archiveURL, paths: paths, installedVersion: installed).map(\.contentName),
            ["BP"]
        )
        let results = try importer.importContent(from: archiveURL, paths: paths, installedVersion: installed)

        XCTAssertEqual(results.map(\.kind), [.behaviorPack, .world, .resourcePack])
        for path in ["behavior_packs/BP/manifest.json", "resource_packs/RP/manifest.json", "minecraftWorlds/Castle/level.dat"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: paths.minecraftMojangURL.appendingPathComponent(path).path), path)
        }
    }

    func testInstalledPacksListsEveryKindWithCleanSortedNames() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url)
        let packURL = paths.minecraftMojangURL.appendingPathComponent("behavior_packs/folder", isDirectory: true)
        let templateURL = paths.minecraftMojangURL.appendingPathComponent("world_templates/Castle", isDirectory: true)
        for url in [packURL, templateURL] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        try Data(#"{"header": {"name": "Cool Pack", "uuid": "1", "min_engine_version": [1, 26, 0]}, "modules": [{"type": "data"}]}"#.utf8)
            .write(to: packURL.appendingPathComponent("manifest.json", isDirectory: false))
        try Data("png".utf8).write(to: packURL.appendingPathComponent("pack_icon.png", isDirectory: false))
        for name in ["§l§eZebra 10", "Zebra 2"] {
            try FileManager.default.createDirectory(
                at: paths.minecraftMojangURL.appendingPathComponent("behavior_packs/\(name)", isDirectory: true),
                withIntermediateDirectories: true
            )
        }

        let installed = InstalledVersion(versionName: "1.21.0.3", versionCode: 1, installPath: temp.url)
        let packs = ContentPackImporter().installedPacks(paths: paths, installedVersion: installed)

        XCTAssertEqual(packs.map(\.kind), [.behaviorPack, .behaviorPack, .behaviorPack, .worldTemplate])
        XCTAssertEqual(packs.map(\.name), ["Cool Pack", "Zebra 2", "Zebra 10", "Castle"])
        XCTAssertEqual(packs.map { $0.iconURL != nil }, [true, false, false, false])
        XCTAssertEqual(packs.map(\.compatibilityWarning?.requiredVersion), ["1.26.0", nil, nil, nil])
    }

    func testBrokenArchiveFailsWithPlainReasonInsteadOfToolOutput() throws {
        let temp = try TemporaryDirectory()
        let paths = AppPaths(baseURL: temp.url.appendingPathComponent("data", isDirectory: true))
        let brokenURL = temp.url.appendingPathComponent("broken.mcpack", isDirectory: false)
        try Data().write(to: brokenURL)

        XCTAssertThrowsError(try ContentPackImporter().importContent(from: brokenURL, paths: paths)) { error in
            XCTAssertFalse(error.localizedDescription.contains("ditto"), error.localizedDescription)
            XCTAssertTrue(error.localizedDescription.contains("could not be unpacked"), error.localizedDescription)
            guard case LauncherError.contentPackImportFailed(_, _, let toolOutput) = error else {
                return XCTFail("\(error)")
            }
            XCTAssertFalse(toolOutput.isEmpty)
        }
    }

    private func archive(_ sourceURL: URL, to archiveURL: URL, keepingParent: Bool) throws {
        let result = try FoundationProcessRunner().run(
            executableURL: URL(fileURLWithPath: "/usr/bin/ditto"),
            arguments: ["-c", "-k"] + (keepingParent ? ["--keepParent"] : []) + [sourceURL.path, archiveURL.path]
        )
        XCTAssertEqual(result.status, 0, result.stderrString)
    }
}

private final class RecordingProcessRunner: ProcessRunning, @unchecked Sendable {
    var tools: [String] = []

    func run(executableURL: URL, arguments: [String]) throws -> ProcessResult {
        tools.append(executableURL.lastPathComponent)
        return try FoundationProcessRunner().run(executableURL: executableURL, arguments: arguments)
    }
}
