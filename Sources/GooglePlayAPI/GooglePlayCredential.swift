import Foundation

public struct GooglePlayCredential: Codable, Sendable, Equatable {
    public var email: String?
    public var masterToken: String
    public var authCookie: String
    var device: GooglePlayDeviceState
}

public struct GooglePlayVersion: Sendable, Equatable {
    public var versionCode: Int
    public var versionName: String?
}

public struct GooglePlayAPK: Sendable, Equatable {
    public enum Kind: Sendable {
        case base
        case split
    }

    public var fileURL: URL
}

public struct GooglePlayDownloadProgress: Sendable, Equatable {
    public var totalBytesReceived: Int64
    public var totalBytesExpected: Int64?
    public var speedBytesPerSecond: Double?
    public var etaSeconds: Double?
}
