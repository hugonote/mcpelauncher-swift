import Foundation
import XCTest
@testable import MinecraftBedrockLauncherCore

final class RuntimeLauncherTests: XCTestCase {
    func testLaunchUsesBundledHelpersWithoutCopyingThemIntoRuntime() throws {
        let temp = try TemporaryDirectory()
        let runtimeURL = temp.url.appendingPathComponent("Runtime", isDirectory: true)
        let runtimeBinURL = runtimeURL.appendingPathComponent("MacOS", isDirectory: true)
        let executableURL = runtimeBinURL.appendingPathComponent("mcpelauncher-client")
        let helpersURL = temp.url.appendingPathComponent("Helpers", isDirectory: true)
        let wrapperURL = helpersURL.appendingPathComponent("mcpelauncher-client-wrapper")

        try FileManager.default.createDirectory(at: runtimeBinURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: helpersURL, withIntermediateDirectories: true)
        for url in [executableURL, wrapperURL] {
            XCTAssertTrue(FileManager.default.createFile(atPath: url.path, contents: Data()))
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        for name in ["mcpelauncher-ui-qt", "mcpelauncher-webview"] {
            let bundledHelperURL = helpersURL.appendingPathComponent(name)
            let runtimeHelperURL = runtimeBinURL.appendingPathComponent(name)
            XCTAssertTrue(FileManager.default.createFile(atPath: bundledHelperURL.path, contents: Data()))
            XCTAssertTrue(FileManager.default.createFile(atPath: runtimeHelperURL.path, contents: Data()))
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bundledHelperURL.path)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: runtimeHelperURL.path)
        }

        let applicationLauncher = RecordingApplicationLauncher()
        try RuntimeLauncher(applicationLauncher: applicationLauncher).launchDetached(
            runtimePath: runtimeURL,
            version: InstalledVersion(versionName: "test", versionCode: 1, installPath: temp.url),
            credentialsHelperDirectory: helpersURL,
            clientWrapperExecutableURL: wrapperURL
        )

        XCTAssertEqual(applicationLauncher.environment?["PATH"]?.split(separator: ":").first, Substring(helpersURL.path))
        XCTAssertEqual(applicationLauncher.environment?["MCPELAUNCHER_CLIENT_EXECUTABLE"], executableURL.path)
        for name in ["mcpelauncher-ui-qt", "mcpelauncher-webview"] {
            XCTAssertFalse(FileManager.default.fileExists(atPath: runtimeBinURL.appendingPathComponent(name).path))
        }
    }
}

private final class RecordingApplicationLauncher: RuntimeApplicationLaunching, @unchecked Sendable {
    var environment: [String: String]?

    func launchApplication(at appURL: URL, arguments: [String], environment: [String: String]) throws {
        self.environment = environment
    }
}
