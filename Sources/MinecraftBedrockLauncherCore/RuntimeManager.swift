import CryptoKit
import Foundation

public struct RuntimeManager: Sendable {
    public static let stableReleaseAPIURL = URL(string: "https://api.github.com/repos/minecraft-linux/macos-builder/releases/latest")!
    public static let stableReleasesAPIURL = URL(string: "https://api.github.com/repos/minecraft-linux/macos-builder/releases?per_page=100")!

    private static let installFolderPrefix = "MinecraftBedrockRuntime-"

    private let paths: AppPaths
    private let processRunner: ProcessRunning
    private let fileManager: FileManager
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    public init(
        paths: AppPaths,
        processRunner: ProcessRunning = FoundationProcessRunner()
    ) {
        self.paths = paths
        self.processRunner = processRunner
    }

    public func installedMetadata() -> RuntimeMetadata? {
        RuntimeMetadata.readJSON(at: paths.runtimeMetadataURL)
    }

    public func removeStaleInstallFolders(in directoryURL: URL = FileManager.default.temporaryDirectory) {
        let names = (try? fileManager.contentsOfDirectory(atPath: directoryURL.path)) ?? []
        for name in names where name.hasPrefix(Self.installFolderPrefix) {
            let folderURL = directoryURL.appendingPathComponent(name, isDirectory: true)
            _ = try? processRunner.run(
                executableURL: URL(fileURLWithPath: "/usr/sbin/diskutil"),
                arguments: ["eject", "force", folderURL.appendingPathComponent("mount", isDirectory: true).path]
            )
            try? fileManager.removeItem(at: folderURL)
        }
        return try? decoder.decode(RuntimeMetadata.self, from: data)
    }

    public func hasInstalledRuntime(version: String? = nil) -> Bool {
        guard (try? RuntimeLauncher()
            .runtimeExecutable(in: paths.runtimeURL)) != nil else {
            return false
        }
        return version.map { installedMetadata()?.version == $0 } ?? true
    }

    public func resolveLatestRelease() async throws -> RuntimeRelease {
        return try await resolveRelease(Self.stableReleaseAPIURL)
    }

    public func resolveRelease(version: String) async throws -> RuntimeRelease {
        let url = URL(string: "https://api.github.com/repos/minecraft-linux/macos-builder/releases/tags/")!
            .appendingPathComponent(version)
        return try await resolveRelease(url)
    }

    public func availableReleases() async throws -> [RuntimeRelease] {
        let releases = try await fetch([GitHubRelease].self, from: Self.stableReleasesAPIURL)
        return Self.runtimeReleases(from: releases)
    }

    public func install(
        _ release: RuntimeRelease,
        progress: @escaping @Sendable (DownloadProgress) -> Void = { _ in }
    ) async throws -> RuntimeMetadata {
        if canReuseInstalledRuntime(for: release) {
            return installedMetadata() ?? RuntimeMetadata(
                version: release.version,
                assetName: release.assetName,
                sourceURL: release.downloadURL
            )
        }

        return try await downloadAndInstall(release, progress: progress)
    }

    private func downloadAndInstall(
        _ release: RuntimeRelease,
        progress: @escaping @Sendable (DownloadProgress) -> Void
    ) async throws -> RuntimeMetadata {
        let tempRoot = fileManager.temporaryDirectory
            .appendingPathComponent("\(Self.installFolderPrefix)\(UUID().uuidString)", isDirectory: true)
        let downloadURL = tempRoot.appendingPathComponent(release.assetName, isDirectory: false)
        let mountURL = tempRoot.appendingPathComponent("mount", isDirectory: true)
        let stagingURL = paths.baseURL.appendingPathComponent("Runtime.installing", isDirectory: true)
        try fileManager.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer {
            try? fileManager.removeItem(at: tempRoot)
        }

        do {
            try await download(release.downloadURL, to: downloadURL, expectedSize: release.size, progress: progress)
        } catch {
            try fileManager.removeItemIfPresent(at: downloadURL)
            try await download(release.downloadURL, to: downloadURL, expectedSize: release.size, progress: progress)
        }

        if let expected = release.sha256?.lowercased(), !expected.isEmpty {
            let actual = try sha256(of: downloadURL)
            if actual != expected {
                throw LauncherError.runtimeChecksumMismatch(expected: expected, actual: actual)
            }
        }

        try fileManager.replaceDirectory(at: stagingURL)
        try installRuntimeFromDMG(downloadURL, mountURL: mountURL, stagingURL: stagingURL)

        try validateRuntime(at: stagingURL)
        let metadata = RuntimeMetadata(
            version: release.version,
            assetName: release.assetName,
            sourceURL: release.downloadURL
        )
        try write(metadata, into: stagingURL)
        try replaceInstalledRuntime(with: stagingURL)
        return metadata
    }

    private func download(
        _ sourceURL: URL,
        to destinationURL: URL,
        expectedSize: Int64?,
        progress: @escaping @Sendable (DownloadProgress) -> Void
    ) async throws {
        var request = URLRequest(url: sourceURL, cachePolicy: .reloadIgnoringLocalCacheData)
        request.timeoutInterval = 10
        try await RuntimeFileDownloader(
            fileManager: fileManager,
            destinationURL: destinationURL,
            expectedSize: expectedSize,
            progress: progress
        ).download(request)
    }

    private func fetch<T: Decodable>(_ type: T.Type, from url: URL) async throws -> T {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LauncherError.runtimeInstallFailed("GitHub release lookup returned HTTP \(http.statusCode) for \(url.absoluteString).")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func resolveRelease(_ apiURL: URL) async throws -> RuntimeRelease {
        let release = try await fetch(GitHubRelease.self, from: apiURL)
        guard let resolved = Self.runtimeRelease(from: release) else {
            throw LauncherError.runtimeReleaseNotFound(apiURL.absoluteString)
        }
        return resolved
    }

    private func installRuntimeFromDMG(_ dmgURL: URL, mountURL: URL, stagingURL: URL) throws {
        try fileManager.replaceDirectory(at: mountURL)
        let attachResult = try processRunner.run(
            executableURL: URL(fileURLWithPath: "/usr/sbin/diskutil"),
            arguments: ["image", "attach", "--mountOptions", "nobrowse", "--readOnly", "--mountPoint", mountURL.path, dmgURL.path]
        )
        guard attachResult.status == 0 else {
            throw LauncherError.runtimeInstallFailed(attachResult.stderrString)
        }
        defer {
            _ = try? processRunner.run(
                executableURL: URL(fileURLWithPath: "/usr/sbin/diskutil"),
                arguments: ["eject", mountURL.path]
            )
        }
        try autoreleasepool {
            let appURL = try findAppBundle(in: mountURL)
            try copyRuntimeFromAppBundle(appURL, to: stagingURL)
        }
    }

    func copyRuntimeFromAppBundle(_ appURL: URL, to destinationURL: URL) throws {
        let contentsURL = appURL.appendingPathComponent("Contents", isDirectory: true)
        let embeddedRuntimeURL = contentsURL.appendingPathComponent("Resources/Minecraft Bedrock", isDirectory: true)
        if hasRuntime(at: embeddedRuntimeURL) {
            try copyRuntimeContents(from: embeddedRuntimeURL, to: destinationURL)
            return
        }

        let armClientURL = contentsURL.appendingPathComponent(
            "MacOS/mcpelauncher-client-arm64-v8a",
            isDirectory: false
        )
        if fileManager.isExecutableFile(atPath: armClientURL.path) {
            try copyAppleSiliconRuntime(from: contentsURL, to: destinationURL)
            return
        }

        for name in ["MacOS", "Frameworks", "Resources"] {
            let source = contentsURL.appendingPathComponent(name, isDirectory: true)
            guard fileManager.fileExists(atPath: source.path) else {
                continue
            }
            for item in try fileManager.contentsOfDirectory(at: source, includingPropertiesForKeys: nil)
            where item.pathExtension != "framework" && item.lastPathComponent != "qml" {
                try fileManager.copyItemReplacingExisting(
                    from: item,
                    to: destinationURL.appendingPathComponent(name, isDirectory: true)
                        .appendingPathComponent(item.lastPathComponent)
                )
            }
        }
    }

    private func copyAppleSiliconRuntime(from contentsURL: URL, to destinationURL: URL) throws {
        let binDestinationURL = destinationURL.appendingPathComponent("bin", isDirectory: true)
        try fileManager.createDirectory(at: binDestinationURL, withIntermediateDirectories: true)

        let executableURL = contentsURL.appendingPathComponent(
            "MacOS/mcpelauncher-client-arm64-v8a",
            isDirectory: false
        )
        try copyItemReplacingExisting(
            from: executableURL,
            to: binDestinationURL.appendingPathComponent("mcpelauncher-client", isDirectory: false)
        )

        let resourcesURL = contentsURL.appendingPathComponent("Resources/mcpelauncher", isDirectory: true)
        guard fileManager.fileExists(atPath: resourcesURL.path) else {
            throw LauncherError.runtimeInstallFailed("Runtime app bundle did not contain Resources/mcpelauncher.")
        }
        try fileManager.copyItemReplacingExisting(
            from: resourcesURL,
            to: destinationURL.appendingPathComponent("share/mcpelauncher", isDirectory: true)
        )

        let frameworksURL = contentsURL.appendingPathComponent("Frameworks", isDirectory: true)
        if fileManager.fileExists(atPath: frameworksURL.path) {
            try copyRuntimeFrameworks(from: frameworksURL, to: destinationURL.appendingPathComponent("Frameworks", isDirectory: true))
        }
    }

    private func copyRuntimeFrameworks(from sourceURL: URL, to destinationURL: URL) throws {
        try fileManager.createDirectory(at: destinationURL, withIntermediateDirectories: true)
        let contents = try fileManager.contentsOfDirectory(
            at: sourceURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )

        for item in contents {
            let name = item.lastPathComponent
            guard item.pathExtension == "dylib" || name == "mvk-angle" else {
                continue
            }
            try fileManager.copyItemReplacingExisting(
                from: item,
                to: destinationURL.appendingPathComponent(name, isDirectory: item.hasDirectoryPath)
            )
        }
    }

    func validateRuntime(at url: URL) throws {
        _ = try RuntimeLauncher().runtimeExecutable(in: url)
        guard hasLauncherDataFiles(at: url) else {
            throw LauncherError.runtimeInstallFailed("Runtime did not contain mcpelauncher Android shim libraries.")
        }
        guard hasGraphicsFrameworks(at: url) else {
            throw LauncherError.runtimeInstallFailed("Runtime did not contain mvk-angle graphics frameworks.")
        }
    }

    private func hasRuntime(at url: URL) -> Bool {
        (try? RuntimeLauncher(fileManager: fileManager, processRunner: processRunner).runtimeExecutable(in: url)) != nil
    }

    private func canReuseInstalledRuntime(for release: RuntimeRelease) -> Bool {
        hasInstalledRuntime()
            && installedMetadata()?.version == release.version
            && hasLauncherDataFiles(at: paths.runtimeURL)
            && hasGraphicsFrameworks(at: paths.runtimeURL)
    }

    private func hasLauncherDataFiles(at runtimeURL: URL) -> Bool {
        let roots = [
            "share/mcpelauncher",
            "Resources/mcpelauncher",
            "Resources/Minecraft Bedrock/mcpelauncher-client",
            "mcpelauncher-client"
        ]
        let requiredLibraries = [
            "lib/arm64-v8a/libc.so",
            "lib/arm64-v8a/liblog.so"
        ]
        return roots.contains { root in
            let rootURL = runtimeURL.appendingPathComponent(root, isDirectory: true)
            return requiredLibraries.allSatisfy {
                fileManager.fileExists(atPath: rootURL.appendingPathComponent($0, isDirectory: false).path)
            }
        }
    }

    func hasGraphicsFrameworks(at runtimeURL: URL) -> Bool {
        let legacyRoot = runtimeURL.appendingPathComponent("Frameworks", isDirectory: true)
        if fileManager.fileExists(atPath: legacyRoot.appendingPathComponent("libEGL.dylib").path),
           fileManager.fileExists(atPath: legacyRoot.appendingPathComponent("libGLESv2.dylib").path) {
            return true
        }
        let roots = [
            runtimeURL.appendingPathComponent("Frameworks/mvk-angle", isDirectory: true),
            runtimeURL.appendingPathComponent("Resources/Minecraft Bedrock/Frameworks/mvk-angle", isDirectory: true)
        ]
        return roots.contains { root in
            fileManager.fileExists(atPath: root.appendingPathComponent("libEGL.dylib", isDirectory: false).path)
                && fileManager.fileExists(atPath: root.appendingPathComponent("libGLESv2.dylib", isDirectory: false).path)
                && fileManager.fileExists(atPath: root.appendingPathComponent("MoltenVK_icd.json", isDirectory: false).path)
        }
    }

    private func write(_ metadata: RuntimeMetadata, into runtimeURL: URL) throws {
        let data = try encoder.encode(metadata)
        try data.write(to: runtimeURL.appendingPathComponent("runtime.json", isDirectory: false), options: [.atomic])
    }

    private func findAppBundle(in directoryURL: URL) throws -> URL {
        if directoryURL.pathExtension == "app" {
            return directoryURL
        }
        guard let enumerator = fileManager.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            throw LauncherError.runtimeInstallFailed("Could not enumerate \(directoryURL.path).")
        }

        for case let url as URL in enumerator where url.pathExtension == "app" {
            return url
        }
        throw LauncherError.runtimeInstallFailed("Downloaded runtime did not contain a .app bundle.")
    }

    private func replaceInstalledRuntime(with stagingURL: URL) throws {
        try fileManager.removeItemIfPresent(at: paths.runtimeURL)
        try fileManager.moveItem(at: stagingURL, to: paths.runtimeURL)
    }

    private func sha256(of fileURL: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: fileURL, options: .alwaysMapped))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    static func selectRuntimeAsset(from assets: [GitHubAsset]) -> GitHubAsset? {
        let dmgAssets = assets.filter { $0.name.lowercased().hasSuffix(".dmg") }
        return dmgAssets.first { $0.name.contains("macOS-x86_64-0.2.") } ?? dmgAssets.first
    }

    static func runtimeReleases(from releases: [GitHubRelease]) -> [RuntimeRelease] {
        releases
            .filter {
                !$0.draft
                    && !$0.prerelease
                    && !$0.tagName.localizedCaseInsensitiveContains("nightly")
                    && !$0.tagName.hasPrefix("v1.17.0-")
                    && $0.tagName.compare("v0.9.1", options: .numeric) != .orderedAscending
            }
            .compactMap(runtimeRelease(from:))
            .sorted { $0.version.compare($1.version, options: .numeric) == .orderedDescending }
    }

    static func runtimeRelease(from release: GitHubRelease) -> RuntimeRelease? {
        guard let asset = selectRuntimeAsset(from: release.assets),
              let url = URL(string: asset.browserDownloadURL) else {
            return nil
        }
        return RuntimeRelease(
            version: release.tagName,
            assetName: asset.name,
            downloadURL: url,
            sha256: asset.sha256Digest,
            size: asset.size
        )
    }

}

private final class RuntimeFileDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let fileManager: FileManager
    private let destinationURL: URL
    private let expectedSize: Int64?
    private let progress: @Sendable (DownloadProgress) -> Void
    private let start = Date()
    private let lock = NSLock()
    private var task: URLSessionDownloadTask?
    private var continuation: CheckedContinuation<Void, Error>?
    private var completionError: Error?

    init(
        fileManager: FileManager,
        destinationURL: URL,
        expectedSize: Int64?,
        progress: @escaping @Sendable (DownloadProgress) -> Void
    ) {
        self.fileManager = fileManager
        self.destinationURL = destinationURL
        self.expectedSize = expectedSize
        self.progress = progress
    }

    func download(_ request: URLRequest) async throws {
        let configuration = URLSessionConfiguration.ephemeral
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        defer {
            session.invalidateAndCancel()
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let task = session.downloadTask(with: request)
                lock.lock()
                self.task = task
                self.continuation = continuation
                lock.unlock()
                if Task.isCancelled {
                    task.cancel()
                    return
                }
                task.resume()
            }
        } onCancel: {
            self.cancel()
        }
    }

    private func cancel() {
        lock.lock()
        let task = task
        lock.unlock()
        task?.cancel()
    }

    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let responseSize = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : nil
        progress(downloadProgress(bytesReceived: totalBytesWritten, totalBytes: expectedSize ?? responseSize))
    }

    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        do {
            if let http = downloadTask.response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw LauncherError.runtimeInstallFailed("Runtime download returned HTTP \(http.statusCode).")
            }

            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.createDirectory(
                at: destinationURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try fileManager.moveItem(at: location, to: destinationURL)
        } catch {
            lock.lock()
            completionError = error
            lock.unlock()
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        lock.lock()
        let continuation = continuation
        self.continuation = nil
        let completionError = error ?? self.completionError
        lock.unlock()

        if let completionError {
            continuation?.resume(throwing: completionError)
        } else {
            continuation?.resume()
        }
    }

    private func downloadProgress(bytesReceived: Int64, totalBytes: Int64?) -> DownloadProgress {
        let elapsed = Date().timeIntervalSince(start)
        let speed = elapsed > 0 ? Double(bytesReceived) / elapsed : nil
        let eta: Double?
        if let totalBytes, let speed, speed > 0, totalBytes > bytesReceived {
            eta = Double(totalBytes - bytesReceived) / speed
        } else {
            eta = nil
        }
        return DownloadProgress(
            bytesReceived: bytesReceived,
            totalBytes: totalBytes,
            speedBytesPerSecond: speed,
            etaSeconds: eta
        )
    }
}

struct RuntimeReleaseManifest: Decodable, Equatable {
    var version: String
    var assetName: String?
    var downloadURL: String
    var sha256: String?
    var size: Int64?
}

struct GitHubRelease: Decodable {
    var tagName: String
    var assets: [GitHubAsset]
    var draft: Bool
    var prerelease: Bool

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case assets
        case draft
        case prerelease
    }
}

struct GitHubAsset: Decodable, Equatable {
    var name: String
    var size: Int64
    var digest: String?
    var browserDownloadURL: String

    var sha256Digest: String? {
        guard let digest, digest.hasPrefix("sha256:") else {
            return nil
        }
        return String(digest.dropFirst("sha256:".count))
    }

    enum CodingKeys: String, CodingKey {
        case name
        case size
        case digest
        case browserDownloadURL = "browser_download_url"
    }
}
