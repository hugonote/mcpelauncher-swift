import Foundation

struct GooglePlayDeviceState: Codable, Sendable, Equatable {
    var androidID: UInt64
    var securityToken: UInt64
    var loggingID: Int64 = GooglePlayRandom.loggingID()
    var consistencyToken: Data
    var deviceDataVersionInfo: String?
    var dfeTocCookie: String?
    var dfeDeviceConfigToken: String?
    var deviceConfigProfileVersion: Int = GooglePlayDeviceDefaults.deviceConfigProfileVersion
    var serial: String
    var macAddress: String
    var meid: String
    var sdkVersion: Int = GooglePlayDeviceDefaults.sdkVersion
    var device: String = GooglePlayDeviceDefaults.device
    var model: String = GooglePlayDeviceDefaults.model
    var manufacturer: String = GooglePlayDeviceDefaults.manufacturer
    var product: String = GooglePlayDeviceDefaults.product
    var locale: String = GooglePlayDeviceDefaults.locale
    var country: String = GooglePlayDeviceDefaults.country
    var timeZone: String = GooglePlayDeviceDefaults.timeZone
    var buildID: String = GooglePlayDeviceDefaults.buildID
    var buildVersionRelease: String = GooglePlayDeviceDefaults.buildVersionRelease
    var buildFingerprint: String = GooglePlayDeviceDefaults.buildFingerprint
    var vendingVersion: Int = GooglePlayDeviceDefaults.vendingVersion
    var vendingVersionString: String = GooglePlayDeviceDefaults.vendingVersionString
    var supportedABIs: [String] = GooglePlayDeviceDefaults.supportedABIs

    var androidIDHex: String {
        String(format: "%016llx", androidID)
    }

    var dfeConsistencyToken: String? {
        if let deviceDataVersionInfo, !deviceDataVersionInfo.isEmpty {
            return deviceDataVersionInfo
        }
        return String(data: consistencyToken, encoding: .utf8).flatMap { $0.isEmpty ? nil : $0 }
    }

    var isDFEBootstrapped: Bool {
        dfeDeviceConfigToken?.isEmpty == false
            && deviceConfigProfileVersion >= GooglePlayDeviceDefaults.deviceConfigProfileVersion
    }
}

extension GooglePlayDeviceState {
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.androidID = try container.decode(UInt64.self, forKey: .androidID)
        self.securityToken = try container.decode(UInt64.self, forKey: .securityToken)
        self.loggingID = try container.decodeIfPresent(Int64.self, forKey: .loggingID) ?? GooglePlayRandom.loggingID()
        self.consistencyToken = try container.decodeIfPresent(Data.self, forKey: .consistencyToken) ?? Data()
        self.deviceDataVersionInfo = try container.decodeIfPresent(String.self, forKey: .deviceDataVersionInfo)
        self.dfeTocCookie = try container.decodeIfPresent(String.self, forKey: .dfeTocCookie)
        self.dfeDeviceConfigToken = try container.decodeIfPresent(String.self, forKey: .dfeDeviceConfigToken)
        self.deviceConfigProfileVersion = try container.decodeIfPresent(Int.self, forKey: .deviceConfigProfileVersion) ?? 0
        self.serial = try container.decode(String.self, forKey: .serial)
        self.macAddress = try container.decode(String.self, forKey: .macAddress)
        self.meid = try container.decode(String.self, forKey: .meid)
        self.sdkVersion = try container.decodeIfPresent(Int.self, forKey: .sdkVersion) ?? GooglePlayDeviceDefaults.sdkVersion
        self.device = try container.decodeIfPresent(String.self, forKey: .device) ?? GooglePlayDeviceDefaults.device
        self.model = try container.decodeIfPresent(String.self, forKey: .model) ?? GooglePlayDeviceDefaults.model
        self.manufacturer = try container.decodeIfPresent(String.self, forKey: .manufacturer) ?? GooglePlayDeviceDefaults.manufacturer
        self.product = try container.decodeIfPresent(String.self, forKey: .product) ?? GooglePlayDeviceDefaults.product
        self.locale = try container.decodeIfPresent(String.self, forKey: .locale) ?? GooglePlayDeviceDefaults.locale
        self.country = try container.decodeIfPresent(String.self, forKey: .country) ?? GooglePlayDeviceDefaults.country
        self.timeZone = try container.decodeIfPresent(String.self, forKey: .timeZone) ?? GooglePlayDeviceDefaults.timeZone
        self.buildID = try container.decodeIfPresent(String.self, forKey: .buildID) ?? GooglePlayDeviceDefaults.buildID
        self.buildVersionRelease = try container.decodeIfPresent(String.self, forKey: .buildVersionRelease)
            ?? GooglePlayDeviceDefaults.buildVersionRelease
        self.buildFingerprint = try container.decodeIfPresent(String.self, forKey: .buildFingerprint)
            ?? GooglePlayDeviceDefaults.buildFingerprint
        self.vendingVersion = try container.decodeIfPresent(Int.self, forKey: .vendingVersion)
            ?? GooglePlayDeviceDefaults.vendingVersion
        self.vendingVersionString = try container.decodeIfPresent(String.self, forKey: .vendingVersionString)
            ?? GooglePlayDeviceDefaults.vendingVersionString
        self.supportedABIs = try container.decodeIfPresent([String].self, forKey: .supportedABIs)
            ?? GooglePlayDeviceDefaults.supportedABIs
    }
}

enum GooglePlayDeviceDefaults {
    static let sdkVersion = 36
    static let device = "D001"
    static let model = "DIY_D001"
    static let manufacturer = "diy"
    static let product = "desktop"
    static let locale = "en_US"
    static let country = "us"
    static let timeZone = "America/New_York"
    static let buildID = "DSKTOP"
    static let buildVersionRelease = "6.0.1"
    static let buildFingerprint = "diy/desktop/desktop:6.0/DSKTOP/desktop:user/release-keys"
    static let vendingVersion = 84_582_130
    static let vendingVersionString = "45.8.21-31 [0] [PR] 747433787"
    static let supportedABIs = ["arm64-v8a", "armeabi-v7a", "armeabi"]
    static let deviceConfigProfileVersion = 3
}

extension GooglePlayDeviceState {
    static func random() -> GooglePlayDeviceState {
        GooglePlayDeviceState(
            androidID: 0,
            securityToken: 0,
            consistencyToken: Data(),
            serial: GooglePlayRandom.hex(byteCount: 6),
            macAddress: GooglePlayRandom.macAddress(),
            meid: GooglePlayRandom.decimalDigits(count: 14)
        )
    }
}

private enum GooglePlayRandom {
    static func data(byteCount: Int) -> Data {
        Data((0..<byteCount).map { _ in UInt8.random(in: 0...UInt8.max) })
    }

    static func hex(byteCount: Int) -> String {
        data(byteCount: byteCount).map { String(format: "%02x", $0) }.joined()
    }

    static func macAddress() -> String {
        (0..<6)
            .map { _ in String(format: "%02x", UInt8.random(in: 0...UInt8.max)) }
            .joined(separator: ":")
    }

    static func decimalDigits(count: Int) -> String {
        (0..<count).map { _ in String(Int.random(in: 0...9)) }.joined()
    }

    static func loggingID() -> Int64 {
        Int64.random(in: 1...Int64.max)
    }
}
