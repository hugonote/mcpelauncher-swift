import Foundation
import FinskyKit

public struct MinecraftGooglePlayClient: Sendable {
    public static let minecraftPackageName = "com.mojang.minecraftpe"

    private let client = FinskyClient()

    public init() {}

    public func auth(email: String, userID: String, oauthToken: String) async throws -> GoogleCredential {
        try await mappingErrors {
            let credential = try await client.auth(
                accessToken: oauthToken,
                fallbackEmail: email.isEmpty ? nil : email,
                userID: userID
            )
            guard let email = credential.email, !email.isEmpty else {
                throw LauncherError.googlePlayCredentialRequiresSignIn
            }
            return GoogleCredential(
                email: email,
                masterToken: credential.masterToken,
                googlePlayCredential: credential
            )
        }
    }

    public func latest(credential: GoogleCredential) async throws -> SupportedMinecraftVersion {
        try await mappingErrors {
            let version = try await client.latest(
                packageName: Self.minecraftPackageName,
                abi: minecraftABI,
                credential: try googlePlayCredential(from: credential)
            )
            return SupportedMinecraftVersion(
                versionName: version.versionName ?? String(version.versionCode),
                versionCode: version.versionCode
            )
        }
    }

    public func download(
        versionCode: Int,
        outputDirectory: URL,
        credential: GoogleCredential,
        progress: @escaping @Sendable (DownloadProgress) -> Void
    ) async throws -> [URL] {
        try await mappingErrors {
            try await client.download(
                packageName: Self.minecraftPackageName,
                versionCode: versionCode,
                abi: minecraftABI,
                credential: try googlePlayCredential(from: credential),
                outputDirectory: outputDirectory
            ) { event in
                progress(DownloadProgress(
                    bytesReceived: event.totalBytesReceived,
                    totalBytes: event.totalBytesExpected,
                    speedBytesPerSecond: event.speedBytesPerSecond,
                    etaSeconds: event.etaSeconds
                ))
            }.map(\.fileURL)
        }
    }

    public func checkDownloadAccess(versionCode: Int, credential: GoogleCredential) async throws {
        try await mappingErrors {
            try await client.checkDownloadAccess(
                packageName: Self.minecraftPackageName,
                versionCode: versionCode,
                abi: minecraftABI,
                credential: try googlePlayCredential(from: credential)
            )
        }
    }

    private func mappingErrors<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as FinskyError {
            throw Self.mapFinskyError(error)
        }
    }

    private func googlePlayCredential(from credential: GoogleCredential) throws -> FinskyCredential {
        guard let googlePlayCredential = credential.googlePlayCredential else {
            throw LauncherError.googlePlayCredentialRequiresSignIn
        }
        return googlePlayCredential
    }

    static func mapFinskyError(_ error: FinskyError) -> LauncherError {
        switch error {
        case .notOwned, .notPurchased, .noEntitlement:
            return .minecraftNotOwned
        case .unavailable(_, let message) where message.localizedCaseInsensitiveContains("deliveryResponse(status=2"):
            return .minecraftNotOwned
        case .httpStatus(let code, _) where code == 401:
            return .googlePlayCredentialRequiresSignIn
        case .invalidAuthResponse:
            return .googlePlayCredentialRequiresSignIn
        case _ where error.localizedDescription.localizedCaseInsensitiveContains("DF-DFERH-01"):
            return .googlePlayRetrievalFailed(error.localizedDescription)
        default:
            return .googlePlayFailed(error.localizedDescription)
        }
    }
}
