import Foundation
import MinecraftBedrockClientWrapperSupport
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

    func testGoogleTokenFileIsPrivateAndRemovedWhenLaunchFails() throws {
        let temp = try TemporaryDirectory()
        let runtimeURL = temp.url.appendingPathComponent("Runtime", isDirectory: true)
        let wrapperURL = temp.url.appendingPathComponent("mcpelauncher-client-wrapper")
        try makeExecutable(at: runtimeURL.appendingPathComponent("bin/mcpelauncher-client"), script: "exit 0")
        try makeExecutable(at: wrapperURL, script: "exit 0")
        let applicationLauncher = FailingApplicationLauncher()

        XCTAssertThrowsError(try RuntimeLauncher(applicationLauncher: applicationLauncher).launchDetached(
            runtimePath: runtimeURL,
            version: InstalledVersion(versionName: "test", versionCode: 1, installPath: temp.url),
            googleCredential: GoogleCredential(email: "player@example.com", masterToken: "secret-token"),
            clientWrapperExecutableURL: wrapperURL
        ))

        XCTAssertEqual(applicationLauncher.filePermissions, 0o600)
        XCTAssertEqual(applicationLauncher.directoryPermissions, 0o700)
        XCTAssertFalse(FileManager.default.fileExists(atPath: try XCTUnwrap(applicationLauncher.credentialPath)))
    }

    func testWarmUpLogAndErrorDoNotContainTheGoogleToken() throws {
        let temp = try TemporaryDirectory()
        let runtimeURL = temp.url.appendingPathComponent("Runtime", isDirectory: true)
        try makeExecutable(
            at: runtimeURL.appendingPathComponent("bin/mcpelauncher-client"),
            script: "echo 'CRED=player@example.com:secret-token'; exit 3"
        )
        let logURL = temp.url.appendingPathComponent("warmup.log", isDirectory: false)

        XCTAssertThrowsError(try RuntimeLauncher().warmUpFirstLaunch(
            runtimePath: runtimeURL,
            version: InstalledVersion(versionName: "test", versionCode: 1, installPath: temp.url),
            compatibilityPatchPath: temp.url,
            dataPath: temp.url,
            credentialsHelperDirectory: temp.url,
            logURL: logURL
        )) { error in
            XCTAssertFalse(error.localizedDescription.contains("secret-token"))
        }
        XCTAssertFalse(try String(contentsOf: logURL, encoding: .utf8).contains("secret-token"))
    }

    func testWarmUpRetriesOnlyTheRunThatCreatesTheToken() throws {
        for (tokenName, firstRunEnding) in [
            ("pass.token", "kill -SEGV $$"),
            ("mcpelauncher-updates-oss.pass", "kill -BUS $$"),
            ("mcpelauncher-updates-oss.pass", "exec sleep 60")
        ] {
            let temp = try TemporaryDirectory()
            let runtimeURL = temp.url.appendingPathComponent("Runtime", isDirectory: true)
            let clientURL = runtimeURL.appendingPathComponent("bin/mcpelauncher-client", isDirectory: false)
            let token = temp.url.appendingPathComponent(tokenName, isDirectory: false).path
            func warmUp(_ script: String) throws -> RuntimeWarmUpResult {
                try makeExecutable(at: clientURL, script: script)
                return try RuntimeLauncher().warmUpFirstLaunch(
                    runtimePath: runtimeURL,
                    version: InstalledVersion(versionName: "test", versionCode: 1, installPath: temp.url),
                    compatibilityPatchPath: temp.url,
                    dataPath: temp.url,
                    credentialsHelperDirectory: temp.url
                )
            }

            XCTAssertEqual(try warmUp("touch '\(token)'; \(firstRunEnding)"), .acceptedFirstRunPairIPCrash, firstRunEnding)
            XCTAssertThrowsError(try warmUp("exit 3"), "a crash with an existing token is a real error")
            XCTAssertEqual(try warmUp("echo 'Loaded libpairipcore'; exec sleep 60"), .loadedPairIP, firstRunEnding)
        }
    }

    func testCredentialCleanupRemovesOnlyItsOwnFolder() throws {
        let temp = try TemporaryDirectory()
        let notesURL = temp.url.appendingPathComponent("notes.txt", isDirectory: false)
        let strayURL = temp.url.appendingPathComponent("credential.json", isDirectory: false)
        try Data("keep".utf8).write(to: notesURL)
        try Data("{}".utf8).write(to: strayURL)

        RuntimeClientWrapperEnvironment.removeCredentialFile(atPath: strayURL.path)

        XCTAssertFalse(FileManager.default.fileExists(atPath: strayURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: notesURL.path))

        let ownURL = try GoogleCredentialFileTransfer.writeCredential(
            GoogleCredential(email: "player@example.com", masterToken: "secret-token")
        )
        GoogleCredentialFileTransfer.removeCredentialFile(at: ownURL)
        XCTAssertFalse(FileManager.default.fileExists(atPath: ownURL.deletingLastPathComponent().path))
    }

    private func makeExecutable(at url: URL, script: String) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\n\(script)\n".utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }
}

private final class FailingApplicationLauncher: RuntimeApplicationLaunching, @unchecked Sendable {
    var credentialPath: String?
    var filePermissions: Int?
    var directoryPermissions: Int?

    func launchApplication(at appURL: URL, arguments: [String], environment: [String: String]) throws {
        if let path = environment[RuntimeClientWrapperEnvironment.googleCredentialFileKey] {
            let directoryPath = URL(fileURLWithPath: path).deletingLastPathComponent().path
            credentialPath = path
            filePermissions = try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int
            directoryPermissions = try FileManager.default.attributesOfItem(atPath: directoryPath)[.posixPermissions] as? Int
        }
        throw CocoaError(.fileNoSuchFile)
    }
}

private final class RecordingApplicationLauncher: RuntimeApplicationLaunching, @unchecked Sendable {
    var environment: [String: String]?

    func launchApplication(at appURL: URL, arguments: [String], environment: [String: String]) throws {
        self.environment = environment
    }
}
