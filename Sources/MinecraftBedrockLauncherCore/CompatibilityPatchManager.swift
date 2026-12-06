import Foundation

public struct CompatibilityPatchManager: @unchecked Sendable {
    public static let defaultModDBURL = URL(string: "https://raw.githubusercontent.com/minecraft-linux/mcpelauncher-moddb/main/moddb.json")!
    static let patchModName = "mcpelauncher-updates"

    static func fetchModDBEntries() async throws -> [ModDBEntry] {
        let (data, response) = try await URLSession.shared.data(from: defaultModDBURL)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LauncherError.runtimeInstallFailed("Compatibility moddb lookup returned HTTP \(http.statusCode).")
        }
        return try JSONDecoder().decode([ModDBEntry].self, from: data)
    }

    private let paths: AppPaths
    private let processRunner: ProcessRunning
    private let fileManager: FileManager
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    public init(
        paths: AppPaths,
        processRunner: ProcessRunning = FoundationProcessRunner(),
        fileManager: FileManager = .default
    ) {
        self.paths = paths
        self.processRunner = processRunner
        self.fileManager = fileManager
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    public func installedMetadata() -> CompatibilityPatchMetadata? {
        guard let data = try? Data(contentsOf: paths.compatibilityPatchMetadataURL) else {
            return nil
        }
        return try? decoder.decode(CompatibilityPatchMetadata.self, from: data)
    }

    public func installedPatchPath(for versionCode: Int, allowsUnsupported: Bool = false) -> URL? {
        guard let metadata = installedMetadata(),
              allowsUnsupported || metadata.supports(versionCode: versionCode),
              fileManager.isExecutableFile(atPath: metadata.installPath.appendingPathComponent("libmcpelauncher-updates.so").path) else {
            return nil
        }
        return metadata.installPath
    }

    public func cleanupOldVersions() {
        let currentVersion = installedMetadata()?.version
        guard let contents = try? fileManager.contentsOfDirectory(
            at: paths.compatibilityPatchesURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        ) else {
            return
        }
        for item in contents {
            guard (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
                  item.lastPathComponent != currentVersion else {
                continue
            }
            try? fileManager.removeItem(at: item)
        }
    }

    public func resolveLatestPatch() async throws -> CompatibilityPatchRelease {
        try Self.patchRelease(from: try await Self.fetchModDBEntries())
    }

    static func patchRelease(from entries: [ModDBEntry]) throws -> CompatibilityPatchRelease {
        guard let entry = entries.first(where: { $0.name == Self.patchModName }) else {
            throw LauncherError.runtimeInstallFailed("mcpelauncher-updates was not found in moddb.")
        }
        guard let version = entry.versions
            .filter({ $0.assets[minecraftABI] != nil })
            .max(by: { newestSupportedCode(in: $0) < newestSupportedCode(in: $1) }),
              let rawAssetURL = version.assets[minecraftABI],
              let assetURL = URL(string: rawAssetURL) else {
            throw LauncherError.runtimeInstallFailed("mcpelauncher-updates did not contain an \(minecraftABI) asset.")
        }

        let supportedVersions = version.compatibleExtraVersions
            .compactMap { extra -> SupportedMinecraftVersion? in
                guard let code = extra.codes[minecraftABI] else { return nil }
                return SupportedMinecraftVersion(versionName: extra.versionName, versionCode: code)
            }
            .sorted { $0.versionCode < $1.versionCode }

        return CompatibilityPatchRelease(entry: entry, version: version, assetURL: assetURL, supportedVersions: supportedVersions)
    }

    public func installLatest() async throws -> CompatibilityPatchMetadata {
        let patch = try await resolveLatestPatch()
        let installPath = paths.compatibilityPatchesURL
            .appendingPathComponent(patch.version.version, isDirectory: true)
            .appendingPathComponent(minecraftABI, isDirectory: true)

        if let metadata = installedMetadata(),
           metadata.version == patch.version.version,
           fileManager.isExecutableFile(atPath: metadata.installPath.appendingPathComponent("libmcpelauncher-updates.so").path) {
            let refreshed = CompatibilityPatchMetadata(
                version: patch.version.version,
                assetURL: patch.assetURL,
                installPath: metadata.installPath,
                supportedVersions: patch.supportedVersions,
                installedAt: metadata.installedAt
            )
            if refreshed != metadata {
                try writeModManifest(patch, to: metadata.installPath.appendingPathComponent("mod.json", isDirectory: false))
                try write(refreshed)
            }
            return refreshed
        }

        let tempRoot = fileManager.temporaryDirectory
            .appendingPathComponent("MinecraftBedrockCompatibility-\(UUID().uuidString)", isDirectory: true)
        let archiveURL = tempRoot.appendingPathComponent(patch.assetURL.lastPathComponent, isDirectory: false)
        let extractURL = tempRoot.appendingPathComponent("extract", isDirectory: true)
        try fileManager.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer {
            try? fileManager.removeItem(at: tempRoot)
        }

        let (downloadedURL, response) = try await URLSession.shared.download(from: patch.assetURL)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LauncherError.runtimeInstallFailed("Compatibility patch download returned HTTP \(http.statusCode).")
        }
        try fileManager.moveItem(at: downloadedURL, to: archiveURL)

        try fileManager.replaceDirectory(at: extractURL)
        if let failure = try processRunner.runDitto(["-x", "-k", archiveURL.path, extractURL.path]) {
            throw LauncherError.runtimeInstallFailed(failure)
        }

        try fileManager.replaceDirectory(at: installPath)
        try fileManager.copyContentsOfDirectory(at: extractURL, to: installPath)
        let patchLibraryURL = installPath.appendingPathComponent("libmcpelauncher-updates.so", isDirectory: false)
        if fileManager.fileExists(atPath: patchLibraryURL.path) {
            try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: patchLibraryURL.path)
        }
        guard fileManager.isExecutableFile(atPath: patchLibraryURL.path) else {
            throw LauncherError.runtimeInstallFailed("Compatibility patch did not contain libmcpelauncher-updates.so.")
        }

        let metadata = CompatibilityPatchMetadata(
            version: patch.version.version,
            assetURL: patch.assetURL,
            installPath: installPath,
            supportedVersions: patch.supportedVersions
        )
        try write(metadata)
        return metadata
    }

    private static func newestSupportedCode(in version: ModDBVersion) -> Int {
        version.compatibleExtraVersions.compactMap { $0.codes[minecraftABI] }.max() ?? 0
    }
}

public struct CompatibilityPatchRelease: Equatable, Sendable {
    var entry: ModDBEntry
    var version: ModDBVersion
    public var assetURL: URL
    public var supportedVersions: [SupportedMinecraftVersion]
}

struct ModDBEntry: Codable, Equatable, Sendable {
    var name: String
    var description: String
    var url: String
    var image: String
    var versions: [ModDBVersion]
}

struct ModDBVersion: Codable, Equatable, Sendable {
    var version: String
    var assets: [String: String]
    var minecraft: String?
    var extraVersions: [ModDBExtraVersion]
    var provides: [String: ModDBProvidedVersions]

    var compatibleExtraVersions: [ModDBExtraVersion] {
        extraVersions + provides.values.flatMap(\.extraVersions)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(String.self, forKey: .version)
        assets = try container.decodeIfPresent([String: String].self, forKey: .assets) ?? [:]
        minecraft = try container.decodeIfPresent(String.self, forKey: .minecraft)
        extraVersions = try container.decodeIfPresent([ModDBExtraVersion].self, forKey: .extraVersions) ?? []
        provides = try container.decodeIfPresent([String: ModDBProvidedVersions].self, forKey: .provides) ?? [:]
    }
}

struct ModDBProvidedVersions: Codable, Equatable, Sendable {
    var extraVersions: [ModDBExtraVersion]
}

struct ModDBExtraVersion: Codable, Equatable, Sendable {
    var versionName: String
    var codes: [String: Int]

    enum CodingKeys: String, CodingKey {
        case versionName = "version_name"
        case codes
    }
}
