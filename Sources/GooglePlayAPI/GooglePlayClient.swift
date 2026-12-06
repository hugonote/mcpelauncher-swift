import Foundation

public struct GooglePlayClient: Sendable {
    private let authService: GooglePlayAuthService
    private let checkinService: GooglePlayCheckinService
    private let bootstrapService: GooglePlayBootstrapService
    private let apiService: GooglePlayAPIService
    private let deliveryService: GooglePlayDeliveryService
    private let downloader: GooglePlayDownloader

    public init() {
        self.init(transport: URLSessionGooglePlayHTTPTransport())
    }

    init(transport: any GooglePlayHTTPTransport) {
        let retryingTransport = GooglePlayRetryingHTTPTransport(base: transport)
        authService = GooglePlayAuthService(transport: transport)
        checkinService = GooglePlayCheckinService(transport: transport)
        bootstrapService = GooglePlayBootstrapService(transport: transport)
        apiService = GooglePlayAPIService(transport: retryingTransport)
        deliveryService = GooglePlayDeliveryService(transport: retryingTransport)
        downloader = GooglePlayDownloader(transport: transport)
    }

    public func auth(
        accessToken: String,
        fallbackEmail: String?
    ) async throws -> GooglePlayCredential {
        var device = GooglePlayDeviceState.random()
        let tokens = try await authService.exchangeAccessToken(
            accessToken: accessToken,
            fallbackEmail: fallbackEmail,
            device: device
        )
        device = try await checkinService.checkin(
            device,
            accountEmail: tokens.email,
            authCookie: tokens.authCookie
        )
        let authCookie = try await authService.requestAndroidMarketAuth(
            email: tokens.email,
            masterToken: tokens.masterToken,
            device: device
        )
        return try await bootstrapService.bootstrap(credential: GooglePlayCredential(
            email: tokens.email,
            masterToken: tokens.masterToken,
            authCookie: authCookie,
            device: device
        ))
    }

    public func latest(
        packageName: String,
        credential: GooglePlayCredential
    ) async throws -> GooglePlayVersion {
        let credential = try await bootstrapService.bootstrap(credential: credential)
        return try await apiService.latest(
            packageName: packageName,
            credential: credential
        )
    }

    public func checkDownloadAccess(
        packageName: String,
        versionCode: Int,
        credential: GooglePlayCredential
    ) async throws {
        let credential = try await bootstrapService.bootstrap(credential: credential)
        _ = try await deliveryService.deliveryFiles(
            packageName: packageName,
            versionCode: versionCode,
            credential: credential
        )
    }

    public func download(
        packageName: String,
        versionCode: Int,
        credential: GooglePlayCredential,
        outputDirectory: URL,
        progress: @Sendable @escaping (GooglePlayDownloadProgress) -> Void
    ) async throws -> [GooglePlayAPK] {
        let credential = try await bootstrapService.bootstrap(credential: credential)
        let files = try await deliveryService.deliveryFiles(
            packageName: packageName,
            versionCode: versionCode,
            credential: credential
        )
        return try await downloader.download(
            packageName: packageName,
            versionCode: versionCode,
            files: files,
            outputDirectory: outputDirectory,
            device: credential.device,
            progress: progress
        )
    }
}
