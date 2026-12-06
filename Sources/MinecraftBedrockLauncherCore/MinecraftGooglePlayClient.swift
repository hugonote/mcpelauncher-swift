import Foundation
import GooglePlayAPI

public struct MinecraftGooglePlayClient: Sendable {
    public static let minecraftPackageName = "com.mojang.minecraftpe"

    private let client = GooglePlayClient()

    public init() {}

    public func auth(email: String, oauthToken: String) async throws -> GoogleCredential {
        try await mappingErrors {
            let credential = try await client.auth(
                accessToken: oauthToken,
                fallbackEmail: email.isEmpty ? nil : email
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
                credential: try googlePlayCredential(from: credential)
            )
        }
    }

    private func mappingErrors<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as GooglePlayError {
            throw Self.mapGooglePlayError(error)
        }
    }

    private func googlePlayCredential(from credential: GoogleCredential) throws -> GooglePlayCredential {
        guard let googlePlayCredential = credential.googlePlayCredential else {
            throw LauncherError.googlePlayCredentialRequiresSignIn
        }
        return googlePlayCredential
    }

    static func mapGooglePlayError(_ error: GooglePlayError) -> LauncherError {
        switch error {
        case .noEntitlement:
            return .minecraftNotOwned
        case .httpStatus(let code, _) where code == 401:
            return .googlePlayCredentialRequiresSignIn
        case .invalidAuthResponse:
            return .googlePlayCredentialRequiresSignIn
        case _ where error.isServerRetrievalFailure:
            return .googlePlayRetrievalFailed(error.localizedDescription)
        default:
            return .googlePlayFailed(error.localizedDescription)
        }
    }
}
