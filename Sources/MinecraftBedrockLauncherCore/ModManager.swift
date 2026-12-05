import Foundation

public struct InstalledMod: Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var catalogName: String?
    public var version: String?
    public var homepage: URL?
    public var minecraftRequirement: String?
    public var isEnabled: Bool
    public var directoryURL: URL
    public var libraryNames: [String]
}

extension InstalledMod {
    public func supports(minecraftVersionName: String?) -> Bool {
        ModCatalog.isCompatible(minecraftRequirement, with: minecraftVersionName)
    }
}

public struct ModCatalogItem: Equatable, Identifiable, Sendable {
    public var id: String { name }

    public var name: String
    public var summary: String
    public var homepage: URL?
    public var version: String
    public var assetURL: URL
    public var minecraftRequirement: String?
    public var isCompatible: Bool

    public init(
        name: String,
        summary: String,
        homepage: URL? = nil,
        version: String,
        assetURL: URL,
        minecraftRequirement: String? = nil,
        isCompatible: Bool = true
    ) {
        self.name = name
        self.summary = summary
        self.homepage = homepage
        self.version = version
        self.assetURL = assetURL
        self.minecraftRequirement = minecraftRequirement
        self.isCompatible = isCompatible
    }

    public var displayName: String {
        var trimmed = name
        for prefix in ["mcpelauncher-", "mcpelauncher"] where trimmed.count > prefix.count && trimmed.hasPrefix(prefix) {
            trimmed = String(trimmed.dropFirst(prefix.count))
            break
        }
        return trimmed
            .split(separator: "-")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }
}

struct MinecraftVersionRequirement: Equatable, Sendable {
    enum Comparison: String, CaseIterable, Sendable {
        case greaterOrEqual = ">="
        case lessOrEqual = "<="
        case exactly = "=="
        case greater = ">"
        case less = "<"
        case equal = "="
    }

    struct Clause: Equatable, Sendable {
        var comparison: Comparison
        var version: [Int]
    }

    var clauses: [Clause]

    init?(_ text: String) {
        var clauses: [Clause] = []
        for part in text.split(separator: ",") {
            var remainder = part.trimmingCharacters(in: .whitespaces)
            var comparison = Comparison.equal
            if let match = Comparison.allCases.first(where: { remainder.hasPrefix($0.rawValue) }) {
                comparison = match
                remainder = String(remainder.dropFirst(match.rawValue.count)).trimmingCharacters(in: .whitespaces)
            }
            let components = remainder.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
            guard !components.isEmpty, !components.contains(nil) else {
                return nil
            }
            clauses.append(Clause(comparison: comparison, version: components.compactMap { $0 }))
        }
        guard !clauses.isEmpty else {
            return nil
        }
        self.clauses = clauses
    }

    func isSatisfied(byVersionName versionName: String) -> Bool {
        guard let installed = MinecraftContentVersion(versionName: versionName) else {
            return true
        }
        return clauses.allSatisfy { clause in
            guard let required = MinecraftContentVersion(manifestComponents: clause.version) else {
                return true
            }
            switch clause.comparison {
            case .greaterOrEqual:
                return !(installed < required)
            case .lessOrEqual:
                return !(required < installed)
            case .exactly, .equal:
                return !(installed < required) && !(required < installed)
            case .greater:
                return required < installed
            case .less:
                return installed < required
            }
        }
    }
}

public struct ModCatalog: Sendable {
    public init() {}

    public func fetch(minecraftVersionName: String?) async throws -> [ModCatalogItem] {
        Self.items(
            from: try await CompatibilityPatchManager.fetchModDBEntries(),
            minecraftVersionName: minecraftVersionName
        )
    }

    static func items(from entries: [ModDBEntry], minecraftVersionName: String?) -> [ModCatalogItem] {
        entries.compactMap { entry -> ModCatalogItem? in
            guard entry.name != CompatibilityPatchManager.patchModName else {
                return nil
            }
            let candidates = entry.versions.compactMap { version -> (ModDBVersion, URL, Bool)? in
                guard let rawURL = version.assets[minecraftABI],
                      let assetURL = URL(string: rawURL),
                      assetURL.scheme == "https" else {
                    return nil
                }
                return (version, assetURL, isCompatible(version.minecraft, with: minecraftVersionName))
            }
            guard let (version, assetURL, isCompatible) = candidates.last(where: { $0.2 }) ?? candidates.last else {
                return nil
            }
            return ModCatalogItem(
                name: entry.name,
                summary: entry.description,
                homepage: webURL(URL(string: entry.url)),
                version: version.version,
                assetURL: assetURL,
                minecraftRequirement: version.minecraft,
                isCompatible: isCompatible
            )
        }
        .sorted {
            if $0.isCompatible != $1.isCompatible {
                return $0.isCompatible
            }
            return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    static func webURL(_ url: URL?) -> URL? {
        ["https", "http"].contains(url?.scheme?.lowercased() ?? "") ? url : nil
    }

    static func isCompatible(_ requirement: String?, with minecraftVersionName: String?) -> Bool {
        guard let requirement,
              let minecraftVersionName,
              let parsed = MinecraftVersionRequirement(requirement) else {
            return true
        }
        return parsed.isSatisfied(byVersionName: minecraftVersionName)
    }
}

public struct ModManager: Sendable {
    static let manifestFileName = "launcher-mod.json"

    private let paths: AppPaths
    private var fileManager: FileManager { .default }
    private let processRunner: ProcessRunning

    public init(
        paths: AppPaths,
        processRunner: ProcessRunning = FoundationProcessRunner()
    ) {
        self.paths = paths
        self.processRunner = processRunner
    }

    public func installedMods() -> [InstalledMod] {
        return fileManager.subdirectories(of: paths.modsURL).compactMap { directoryURL -> InstalledMod? in
            let libraryNames = libraries(in: directoryURL).map(\.lastPathComponent)
            guard !libraryNames.isEmpty else {
                return nil
            }
            let manifest = readManifest(in: directoryURL)
            return InstalledMod(
                id: directoryURL.lastPathComponent,
                name: manifest?.name ?? directoryURL.lastPathComponent,
                catalogName: manifest?.catalogName,
                version: manifest?.version,
                homepage: ModCatalog.webURL(manifest?.homepage),
                minecraftRequirement: manifest?.minecraftRequirement,
                isEnabled: manifest?.isEnabled ?? true,
                directoryURL: directoryURL,
                libraryNames: libraryNames
            )
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public func enabledModDirectories(minecraftVersionName: String?) -> [URL] {
        installedMods()
            .filter { $0.isEnabled && $0.supports(minecraftVersionName: minecraftVersionName) }
            .map(\.directoryURL)
    }

    @discardableResult
    public func install(from fileURL: URL, catalogItem: ModCatalogItem? = nil) throws -> InstalledMod {
        let workURL = paths.modsURL.appendingPathComponent(".install-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: workURL, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workURL) }

        let payloadURL: URL
        switch fileURL.pathExtension.lowercased() {
        case "so":
            guard Self.isAppleSiliconLibrary(at: fileURL) else {
                throw LauncherError.modInstallFailed("\(fileURL.lastPathComponent) is not an \(minecraftABI) Android library.")
            }
            payloadURL = workURL.appendingPathComponent("payload", isDirectory: true)
            try fileManager.createDirectory(at: payloadURL, withIntermediateDirectories: true)
            try fileManager.copyItem(
                at: fileURL,
                to: payloadURL.appendingPathComponent(fileURL.lastPathComponent, isDirectory: false)
            )
        case "zip":
            let extractURL = workURL.appendingPathComponent("extract", isDirectory: true)
            try fileManager.createDirectory(at: extractURL, withIntermediateDirectories: true)
            if let failure = try processRunner.runDitto(["-x", "-k", fileURL.path, extractURL.path]) {
                throw LauncherError.modInstallFailed(failure)
            }
            payloadURL = try modRoot(in: extractURL)
        default:
            throw LauncherError.modInstallFailed("\(fileURL.lastPathComponent) is not a .so library or .zip archive.")
        }

        let fallbackName = Self.defaultName(for: fileURL)
        let folderName = ContentPackImporter.sanitizedFolderName(catalogItem?.name ?? fallbackName)
            .replacingOccurrences(of: ",", with: " ")
        let destinationURL = paths.modsURL.appendingPathComponent(folderName, isDirectory: true)
        let manifest = ModManifest(
            name: catalogItem?.displayName ?? fallbackName,
            catalogName: catalogItem?.name,
            version: catalogItem?.version,
            homepage: catalogItem?.homepage,
            minecraftRequirement: catalogItem?.minecraftRequirement,
            isEnabled: readManifest(in: destinationURL)?.isEnabled ?? true
        )
        try write(manifest, in: payloadURL)

        try fileManager.removeItemIfPresent(at: destinationURL)
        try fileManager.moveItem(at: payloadURL, to: destinationURL)

        guard let installed = installedMods().first(where: { $0.id == folderName }) else {
            throw LauncherError.modInstallFailed("The mod could not be read after installation.")
        }
        return installed
    }

    @discardableResult
    public func install(_ item: ModCatalogItem) async throws -> InstalledMod {
        guard item.assetURL.scheme == "https" else {
            throw LauncherError.modInstallFailed("\(item.displayName) does not have a secure download link.")
        }
        let (downloadedURL, response) = try await URLSession.shared.download(from: item.assetURL)
        defer { try? fileManager.removeItem(at: downloadedURL) }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LauncherError.modInstallFailed("The download of \(item.displayName) returned HTTP \(http.statusCode).")
        }

        let tempRoot = fileManager.temporaryDirectory
            .appendingPathComponent("MinecraftBedrockMod-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: tempRoot) }

        let assetURL = tempRoot.appendingPathComponent(item.assetURL.lastPathComponent, isDirectory: false)
        try fileManager.moveItem(at: downloadedURL, to: assetURL)
        return try install(from: assetURL, catalogItem: item)
    }

    public func setEnabled(_ isEnabled: Bool, for mod: InstalledMod) throws {
        var manifest = readManifest(in: mod.directoryURL) ?? ModManifest(
            name: mod.name,
            catalogName: mod.catalogName,
            version: mod.version,
            homepage: mod.homepage,
            minecraftRequirement: mod.minecraftRequirement,
            isEnabled: isEnabled
        )
        manifest.isEnabled = isEnabled
        try write(manifest, in: mod.directoryURL)
    }

    private static func isAppleSiliconLibrary(at url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return false
        }
        defer { try? handle.close() }
        guard let header = try? handle.read(upToCount: 20),
              header.count == 20,
              header.prefix(4).elementsEqual([0x7F, 0x45, 0x4C, 0x46]) else {
            return false
        }
        return UInt16(header[header.startIndex + 18]) | UInt16(header[header.startIndex + 19]) << 8 == 183
    }

    private func libraries(in directoryURL: URL) -> [URL] {
        let contents = (try? fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return contents
            .filter {
                $0.pathExtension.lowercased() == "so"
                    && (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func modRoot(in extractURL: URL) throws -> URL {
        var queue = [extractURL]
        while !queue.isEmpty {
            let directoryURL = queue.removeFirst()
            if libraries(in: directoryURL).contains(where: Self.isAppleSiliconLibrary(at:)) {
                return directoryURL
            }

            queue += fileManager.subdirectories(of: directoryURL)
                .filter { $0.lastPathComponent != "__MACOSX" }
                .sorted { $0.path < $1.path }
        }
        throw LauncherError.modInstallFailed("The archive does not contain an \(minecraftABI) mod library (.so).")
    }

    private func readManifest(in directoryURL: URL) -> ModManifest? {
        ModManifest.readJSON(at: directoryURL.appendingPathComponent(Self.manifestFileName, isDirectory: false))
    }

    private func write(_ manifest: ModManifest, in directoryURL: URL) throws {
        try manifest.writeJSON(to: directoryURL.appendingPathComponent(Self.manifestFileName, isDirectory: false))
    }

    private static func defaultName(for fileURL: URL) -> String {
        let stem = fileURL.deletingPathExtension().lastPathComponent
        if fileURL.pathExtension.lowercased() == "so", stem.count > 3, stem.hasPrefix("lib") {
            return String(stem.dropFirst(3))
        }
        return stem
    }
}

private struct ModManifest: Codable {
    var name: String
    var catalogName: String?
    var version: String?
    var homepage: URL?
    var minecraftRequirement: String?
    var isEnabled: Bool
}
