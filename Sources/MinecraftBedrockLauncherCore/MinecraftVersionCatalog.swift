import Foundation

public struct MinecraftVersionListing: Equatable, Identifiable, Sendable {
    public var id: Int { versionCode }

    public var versionName: String
    public var versionCode: Int
    public var isSupported: Bool

    public init(versionName: String, versionCode: Int, isSupported: Bool) {
        self.versionName = versionName
        self.versionCode = versionCode
        self.isSupported = isSupported
    }
}

public struct MinecraftVersionCatalog: Sendable {
    public static let defaultVersionDBURL = URL(
        string: "https://raw.githubusercontent.com/minecraft-linux/mcpelauncher-versiondb/master/versions.arm64-v8a.json.min"
    )!

    public init() {}

    public func fetchReleases() async throws -> [SupportedMinecraftVersion] {
        let request = URLRequest(url: Self.defaultVersionDBURL, cachePolicy: .reloadIgnoringLocalCacheData)
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LauncherError.googlePlayFailed("Minecraft version list returned HTTP \(http.statusCode).")
        }
        return try Self.releases(fromVersionDB: data)
    }

    static func releases(fromVersionDB data: Data) throws -> [SupportedMinecraftVersion] {
        guard let rows = try JSONSerialization.jsonObject(with: data) as? [[Any]] else {
            throw LauncherError.googlePlayFailed("Minecraft version list has an unexpected format.")
        }
        return rows.compactMap { row in
            guard row.count >= 2,
                  let code = (row[0] as? NSNumber)?.intValue,
                  let name = row[1] as? String,
                  !name.isEmpty else {
                return nil
            }
            let isBeta = row.count > 2 && ((row[2] as? NSNumber)?.intValue ?? 0) != 0
            return isBeta ? nil : SupportedMinecraftVersion(versionName: name, versionCode: code)
        }
    }

    public static func listings(
        supported: [SupportedMinecraftVersion],
        releases: [SupportedMinecraftVersion],
        includesUnsupported: Bool,
        alwaysListed: [SupportedMinecraftVersion] = []
    ) -> [MinecraftVersionListing] {
        var byCode: [Int: MinecraftVersionListing] = [:]
        if includesUnsupported, let oldestSupported = supported.map(\.versionCode).min() {
            for release in releases where release.versionCode > oldestSupported {
                byCode[release.versionCode] = MinecraftVersionListing(
                    versionName: release.versionName,
                    versionCode: release.versionCode,
                    isSupported: false
                )
            }
        }
        let supportedCodes = Set(supported.map(\.versionCode))
        for version in alwaysListed {
            byCode[version.versionCode] = MinecraftVersionListing(
                versionName: version.versionName,
                versionCode: version.versionCode,
                isSupported: supportedCodes.contains(version.versionCode)
            )
        }
        for version in supported {
            byCode[version.versionCode] = MinecraftVersionListing(
                versionName: version.versionName,
                versionCode: version.versionCode,
                isSupported: true
            )
        }
        return byCode.values.sorted { $0.versionCode > $1.versionCode }
    }
}
