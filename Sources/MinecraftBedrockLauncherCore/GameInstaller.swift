import Foundation

public struct GameInstaller: Sendable {
    private var fileManager: FileManager { .default }
    private let processRunner: ProcessRunning

    public init(
        processRunner: ProcessRunning = FoundationProcessRunner()
    ) {
        self.processRunner = processRunner
    }

    public func install(
        apkFiles: [URL],
        latestVersion: SupportedMinecraftVersion,
        versionsDirectory: URL
    ) throws -> InstalledVersion {
        guard !apkFiles.isEmpty else {
            throw LauncherError.invalidAPK(versionsDirectory, reason: "No APK files were provided.")
        }

        try fileManager.createDirectory(at: versionsDirectory, withIntermediateDirectories: true)
        let workURL = versionsDirectory.appendingPathComponent(".install-\(UUID().uuidString)", isDirectory: true)
        let extractURL = workURL.appendingPathComponent("merged", isDirectory: true)
        defer { try? fileManager.removeItem(at: workURL) }
        try fileManager.createDirectory(at: extractURL, withIntermediateDirectories: true)

        for (index, apkURL) in apkFiles.enumerated() {
            let result = try processRunner.run(
                executableURL: URL(fileURLWithPath: "/usr/bin/unzip"),
                arguments: ["-qq", "-o", apkURL.path, "assets/*", "lib/*", "res/raw/*", "res/drawable-xxxhdpi-v4/icon.png"]
                    + (index == 0 ? ["AndroidManifest.xml"] : [])
                    + ["-d", extractURL.path]
            )
            guard [0, 11].contains(result.status) else {
                throw LauncherError.invalidAPK(apkURL, reason: result.stderrString)
            }
        }
        let resURL = extractURL.appendingPathComponent("res", isDirectory: true)
        let assetsURL = extractURL.appendingPathComponent("assets", isDirectory: true)
        let rawURL = resURL.appendingPathComponent("raw", isDirectory: true)
        if fileManager.fileExists(atPath: rawURL.path) {
            try fileManager.copyContentsOfDirectory(at: rawURL, to: assetsURL)
        }
        let iconURL = resURL.appendingPathComponent("drawable-xxxhdpi-v4/icon.png", isDirectory: false)
        if fileManager.fileExists(atPath: iconURL.path) {
            try fileManager.copyItemReplacingExisting(from: iconURL, to: assetsURL.appendingPathComponent("icon.png"))
        }
        try fileManager.removeItemIfPresent(at: resURL)

        let manifestURL = extractURL.appendingPathComponent("AndroidManifest.xml", isDirectory: false)
        guard fileManager.fileExists(atPath: manifestURL.path) else {
            throw LauncherError.invalidAPK(extractURL, reason: "AndroidManifest.xml was not found.")
        }

        let minecraftLibraryURL = extractURL
            .appendingPathComponent("lib", isDirectory: true)
            .appendingPathComponent(minecraftABI, isDirectory: true)
            .appendingPathComponent("libminecraftpe.so", isDirectory: false)
        guard fileManager.fileExists(atPath: minecraftLibraryURL.path) else {
            throw LauncherError.noCompatibleMinecraftLibrary(extractURL)
        }

        let targetURL = versionsDirectory.appendingPathComponent(
            ContentPackImporter.sanitizedFolderName(latestVersion.versionName),
            isDirectory: true
        )
        try fileManager.removeItemIfPresent(at: targetURL)
        try fileManager.moveItem(at: extractURL, to: targetURL)

        return InstalledVersion(
            versionName: latestVersion.versionName,
            versionCode: latestVersion.versionCode,
            installPath: targetURL
        )
    }
}
