import Foundation
import Security

public protocol CredentialStore: Sendable {
    func loadCredential() throws -> GoogleCredential?
    func saveCredential(_ credential: GoogleCredential) throws
    func clearCredential() throws
}

public final class KeychainCredentialStore: CredentialStore, Sendable {
    private let service = "local.minecraft.bedrock.swift-launcher"
    private let account = "google-play"
    private let encoder = JSONEncoder()

    public init() {}

    public func loadCredential() throws -> GoogleCredential? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        if status == errSecUserCanceled || status == errSecAuthFailed {
            throw KeychainError.accessDenied
        }
        guard status == errSecSuccess else {
            throw KeychainError.unhandledStatus(status)
        }
        guard let data = item as? Data else {
            throw KeychainError.invalidData
        }
        return try Self.decodeCredential(data)
    }

    static func decodeCredential(_ data: Data) throws -> GoogleCredential {
        let decoder = JSONDecoder()
        do {
            return try decoder.decode(GoogleCredential.self, from: data)
        } catch DecodingError.keyNotFound(let key, let context) where key.stringValue == "userID" {
            guard var saved = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  var play = saved["finskyCredential"] as? [String: Any] else {
                throw DecodingError.keyNotFound(key, context)
            }
            play["userID"] = saved["userID"] as? String ?? ""
            saved["finskyCredential"] = play
            return try decoder.decode(GoogleCredential.self, from: JSONSerialization.data(withJSONObject: saved))
        }
    }

    public func saveCredential(_ credential: GoogleCredential) throws {
        let data = try encoder.encode(credential)
        var query = baseQuery()
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        query[kSecAttrLabel as String] = "Google Play credential"
        query[kSecAttrDescription as String] = "Google Play credential for Minecraft Bedrock Launcher"
        query[kSecAttrComment as String] = "Stores Google Play auth and device state used to check and download Minecraft."
        let addStatus = SecItemAdd(query as CFDictionary, nil)
        if addStatus == errSecSuccess {
            return
        }
        guard addStatus == errSecDuplicateItem else {
            throw KeychainError.unhandledStatus(addStatus)
        }

        let deleteStatus = SecItemDelete(baseQuery() as CFDictionary)
        guard deleteStatus == errSecSuccess || deleteStatus == errSecItemNotFound else {
            throw KeychainError.unhandledStatus(deleteStatus)
        }
        let retryStatus = SecItemAdd(query as CFDictionary, nil)
        guard retryStatus == errSecSuccess else {
            throw KeychainError.unhandledStatus(retryStatus)
        }
    }

    public func clearCredential() throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unhandledStatus(status)
        }
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

public enum KeychainError: Error, LocalizedError, Equatable {
    case accessDenied
    case unhandledStatus(OSStatus)
    case invalidData

    public var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "Keychain access was denied."
        case .unhandledStatus(let status):
            return "Keychain operation failed with status \(status)."
        case .invalidData:
            return "Keychain item did not contain credential data."
        }
    }
}
