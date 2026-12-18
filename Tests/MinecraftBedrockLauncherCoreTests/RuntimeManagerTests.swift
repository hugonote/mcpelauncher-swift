import XCTest
@testable import MinecraftBedrockLauncherCore

final class RuntimeManagerTests: XCTestCase {
    func testStagedReplacementPreservesOriginalOnFailureAndSwapsOnSuccess() throws {
        let temp = try TemporaryDirectory()
        let manager = FileManager.default
        let runtime = temp.url.appendingPathComponent("Runtime", isDirectory: true)
        let staging = temp.url.appendingPathComponent("staging", isDirectory: true)
        try manager.createDirectory(at: runtime, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: runtime.appendingPathComponent("client"))
        XCTAssertThrowsError(try manager.installStagedDirectory(staging, at: runtime))
        XCTAssertEqual(try Data(contentsOf: runtime.appendingPathComponent("client")), Data("old".utf8))

        try manager.createDirectory(at: staging, withIntermediateDirectories: true)
        try Data("new".utf8).write(to: staging.appendingPathComponent("client"))
        try manager.installStagedDirectory(staging, at: runtime)
        XCTAssertEqual(try Data(contentsOf: runtime.appendingPathComponent("client")), Data("new".utf8))
        XCTAssertEqual(try Data(contentsOf: staging.appendingPathComponent("client")), Data("old".utf8))
    }

    func testReleaseListLeavesOutVersionsThatCannotInstallOnAppleSilicon() {
        func release(_ tag: String, prerelease: Bool = false) -> GitHubRelease {
            GitHubRelease(
                tagName: tag,
                assets: [GitHubAsset(name: "\(tag).dmg", size: 1, browserDownloadURL: "https://example.com/\(tag).dmg")],
                draft: false,
                prerelease: prerelease
            )
        }

        let listed = RuntimeManager.runtimeReleases(from: [
            release("stable"),
            release("v0.9.0-405"),
            release("v0.9.1-431"),
            release("v0.10.0-435"),
            release("v1.8.5"),
            release("v1.x-nightly-552"),
            release("v1.17.0-485"),
            release("v1.7.6-572-1", prerelease: true)
        ])

        XCTAssertEqual(listed.map(\.version), ["v1.8.5", "v0.10.0-435", "v0.9.1-431"])
    }

    func testStaleInstallFoldersAreDetachedAndRemoved() throws {
        let temp = try TemporaryDirectory()
        let staleURL = temp.url.appendingPathComponent("MinecraftBedrockRuntime-stale", isDirectory: true)
        let stagingURL = temp.url.appendingPathComponent("Runtime.installing-stale", isDirectory: true)
        let otherURL = temp.url.appendingPathComponent("SomethingElse", isDirectory: true)
        for url in [staleURL, stagingURL, otherURL] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        try Data("dmg".utf8).write(to: staleURL.appendingPathComponent("runtime.dmg", isDirectory: false))
        let runner = DetachRecordingProcessRunner()

        RuntimeManager(paths: AppPaths(baseURL: temp.url), processRunner: runner).removeStaleInstallFolders(in: temp.url)

        XCTAssertEqual(runner.calls, [["eject", "force", staleURL.appendingPathComponent("mount").path]])
        XCTAssertFalse(FileManager.default.fileExists(atPath: staleURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: stagingURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: otherURL.path))
    }

    func testRuntimeDownloadWithWrongChecksumIsRejected() async throws {
        let temp = try TemporaryDirectory()
        let dmgURL = temp.url.appendingPathComponent("runtime.dmg", isDirectory: false)
        try Data("not the runtime".utf8).write(to: dmgURL)
        let manager = RuntimeManager(
            paths: AppPaths(baseURL: temp.url.appendingPathComponent("AppData", isDirectory: true)),
            processRunner: DetachRecordingProcessRunner()
        )
        let release = RuntimeRelease(
            version: "v1",
            assetName: "runtime.dmg",
            downloadURL: dmgURL,
            sha256: String(repeating: "0", count: 64)
        )

        do {
            _ = try await manager.install(release)
            XCTFail("A download with the wrong checksum must not install.")
        } catch LauncherError.runtimeChecksumMismatch {
        }
    }

    func testRuntimeCopiedFromEitherUpstreamLayoutPassesValidation() throws {
        for clientName in ["mcpelauncher-client", "mcpelauncher-client-arm64-v8a"] {
            let temp = try TemporaryDirectory()
            let appURL = temp.url.appendingPathComponent("Launcher.app", isDirectory: true)
            for path in [
                "MacOS/\(clientName)",
                "Frameworks/libEGL.dylib",
                "Frameworks/libGLESv2.dylib",
                "Resources/mcpelauncher/lib/arm64-v8a/libc.so",
                "Resources/mcpelauncher/lib/arm64-v8a/liblog.so"
            ] {
                let url = appURL.appendingPathComponent("Contents/\(path)", isDirectory: false)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                XCTAssertTrue(FileManager.default.createFile(atPath: url.path, contents: Data(), attributes: [.posixPermissions: 0o755]))
            }
            let manager = RuntimeManager(paths: AppPaths(baseURL: temp.url))
            let runtimeURL = temp.url.appendingPathComponent("Runtime", isDirectory: true)

            try manager.copyRuntimeFromAppBundle(appURL, to: runtimeURL)

            XCTAssertNoThrow(try manager.validateRuntime(at: runtimeURL), clientName)
        }
    }

    func testRuntimeAssetIsTheBuildThatRunsOnAppleSilicon() {
        func picked(_ names: [String]) -> String? {
            RuntimeManager.selectRuntimeAsset(from: names.map {
                GitHubAsset(name: $0, size: 1, browserDownloadURL: "https://example.com/\($0)")
            })?.name
        }
        XCTAssertEqual(
            picked([
                "appcast.xml",
                "Minecraft_Bedrock_Launcher_v1.7.6-macOS-x86_64-0.0.572_macOS_10.10.0.dmg",
                "Minecraft_Bedrock_Launcher_v1.7.6-macOS-x86_64-0.1.572_macOS_10.12.0.dmg",
                "Minecraft_Bedrock_Launcher_v1.7.6-macOS-x86_64-0.2.572_macOS_10.13.0.dmg"
            ]),
            "Minecraft_Bedrock_Launcher_v1.7.6-macOS-x86_64-0.2.572_macOS_10.13.0.dmg"
        )
        XCTAssertEqual(picked(["Minecraft.Bedrock.Launcher.dmg"]), "Minecraft.Bedrock.Launcher.dmg")
        XCTAssertNil(picked(["appcast.xml"]))
    }
}

private final class DetachRecordingProcessRunner: ProcessRunning, @unchecked Sendable {
    var calls: [[String]] = []

    func run(executableURL: URL, arguments: [String]) throws -> ProcessResult {
        calls.append(arguments)
        return ProcessResult(status: 0, stderr: Data())
    }
}
