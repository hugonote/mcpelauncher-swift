import Foundation

struct GooglePlayHTTPCookie: Sendable, Equatable {
    var name: String
    var value: String

    var headerValue: String {
        "\(name)=\(value)"
    }
}

struct GooglePlayDeliveryFile: Sendable, Equatable {
    var kind: GooglePlayAPK.Kind
    var splitName: String?
    var downloadURL: URL
    var sizeBytes: Int64?
    var sha256: String?
    var downloadAuthCookie: GooglePlayHTTPCookie?

    var needsUnnamedSplitIndex: Bool {
        kind == .split && safeSplitName == nil
    }

    func outputFileName(packageName: String, versionCode: Int, unnamedSplitIndex: Int) -> String {
        let safePackage = packageName.googlePlaySafeFileComponent
        switch kind {
        case .base:
            return "\(safePackage)-\(versionCode)-base.apk"
        case .split:
            return "\(safePackage)-\(versionCode)-split-\(safeSplitName ?? String(unnamedSplitIndex)).apk"
        }
    }

    private var safeSplitName: String? {
        guard let splitName, !splitName.isEmpty else {
            return nil
        }
        return splitName.googlePlaySafeFileComponent
    }
}

struct GooglePlayDeliveryService: Sendable {
    let transport: any GooglePlayHTTPTransport

    func deliveryFiles(
        packageName: String,
        versionCode: Int,
        credential: GooglePlayCredential
    ) async throws -> [GooglePlayDeliveryFile] {
        let request = GooglePlayHTTPRequest.delivery(packageName: packageName, versionCode: versionCode, credential: credential)

        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response, packageName: packageName)

        return try GooglePlayDeliveryService.parseDelivery(
            from: response.body,
            packageName: packageName
        )
    }

    static func parseDelivery(
        from data: Data,
        packageName: String
    ) throws -> [GooglePlayDeliveryFile] {
        if let text = String(data: data, encoding: .utf8),
           let entitlementError = GooglePlayError.entitlementError(in: text, packageName: packageName) {
            throw entitlementError
        }

        let wrapper = try GooglePlay_DFE_ResponseWrapper(googlePlayBody: data)
        guard let response = wrapper.payload?.deliveryResponse else {
            throw GooglePlayError.invalidResponse(
                "Google Play response did not contain deliveryResponse. \(wrapper.googlePlayDiagnosticSummary)"
            )
        }
        if let status = response.status, status != 1 {
            if status == 2, response.appDeliveryData == nil {
                throw GooglePlayError.noEntitlement(packageName: packageName)
            }
            throw GooglePlayError.unavailable(
                packageName: packageName,
                message: "\(wrapper.googlePlayDiagnosticSummary)"
            )
        }
        guard let deliveryData = response.appDeliveryData else {
            throw GooglePlayError.unavailable(
                packageName: packageName,
                message: "\(wrapper.googlePlayDiagnosticSummary)"
            )
        }

        let files = parseDeliveryData(deliveryData)

        let ordered = files.sorted { lhs, rhs in
            if lhs.kind != rhs.kind {
                return lhs.kind == .base
            }
            return (lhs.splitName ?? "") < (rhs.splitName ?? "")
        }

        guard ordered.contains(where: { $0.kind == .base }) else {
            throw GooglePlayError.invalidResponse("Delivery response did not contain base APK URL.")
        }

        return ordered
    }

    private static func parseDeliveryData(_ deliveryData: GooglePlay_DFE_AndroidAppDeliveryData) -> [GooglePlayDeliveryFile] {
        let cookie = deliveryData.downloadAuthCookie.first.flatMap(GooglePlayHTTPCookie.init)
        var files: [GooglePlayDeliveryFile] = []
        if !deliveryData.downloadURL.isEmpty, let url = URL(string: deliveryData.downloadURL) {
            files.append(GooglePlayDeliveryFile(
                kind: .base,
                splitName: nil,
                downloadURL: url,
                sizeBytes: deliveryData.downloadSize,
                sha256: deliveryData.sha256.isEmpty ? nil : deliveryData.sha256,
                downloadAuthCookie: cookie
            ))
        }
        for split in deliveryData.splitDeliveryData {
            guard !split.downloadURL.isEmpty, let url = URL(string: split.downloadURL) else {
                continue
            }
            files.append(GooglePlayDeliveryFile(
                kind: .split,
                splitName: split.id.isEmpty ? nil : split.id,
                downloadURL: url,
                sizeBytes: split.downloadSize,
                sha256: split.sha256.isEmpty ? nil : split.sha256,
                downloadAuthCookie: cookie
            ))
        }
        return files
    }
}

private extension GooglePlayHTTPCookie {
    init?(_ cookie: GooglePlay_DFE_HTTPCookie) {
        guard !cookie.name.isEmpty else {
            return nil
        }
        self.init(name: cookie.name, value: cookie.value)
    }
}
