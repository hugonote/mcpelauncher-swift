import Foundation

struct GooglePlayAPIService: Sendable {
    let transport: any GooglePlayHTTPTransport

    func latest(
        packageName: String,
        credential: GooglePlayCredential
    ) async throws -> GooglePlayVersion {
        let request = GooglePlayHTTPRequest(
            method: .get,
            url: GooglePlayEndpoints.detailsURL.appending(queryItems: [
                URLQueryItem(name: "doc", value: packageName)
            ]),
            headers: GooglePlayHeaders.dfeHeaders(credential: credential)
        )

        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response, packageName: packageName)

        do {
            return try GooglePlayAPIService.parseVersion(from: response.body)
        } catch GooglePlayError.versionCodeMissing {
            do {
                return try await bulkLatest(
                    packageName: packageName,
                    credential: credential
                )
            } catch GooglePlayError.versionCodeMissing {
                return try await deliveryLatest(
                    packageName: packageName,
                    credential: credential
                )
            }
        }
    }

    private func bulkLatest(
        packageName: String,
        credential: GooglePlayCredential
    ) async throws -> GooglePlayVersion {
        var entry = GooglePlay_DFE_BulkDetailsRequestEntry()
        entry.docid = packageName
        entry.includeDetails = true

        var body = GooglePlay_DFE_BulkDetailsRequest()
        body.entry = [entry]

        let request = GooglePlayHTTPRequest.protobufPost(
            GooglePlayEndpoints.bulkDetailsURL,
            body: try body.serializedData(),
            credential: credential
        )

        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response, packageName: packageName)
        return try GooglePlayAPIService.parseVersion(from: response.body)
    }

    private func deliveryLatest(
        packageName: String,
        credential: GooglePlayCredential
    ) async throws -> GooglePlayVersion {
        let request = GooglePlayHTTPRequest.delivery(packageName: packageName, versionCode: nil, credential: credential)

        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response, packageName: packageName)

        let wrapper = try GooglePlay_DFE_ResponseWrapper(googlePlayBody: response.body)
        guard let deliveryData = wrapper.payload?.deliveryResponse?.appDeliveryData,
              let versionCode = deliveryData.additionalFile.compactMap(\.versionCode).max() else {
            throw GooglePlayError.invalidResponse(
                "Google Play delivery response did not contain latest file versionCode. \(wrapper.googlePlayDiagnosticSummary)"
            )
        }
        return GooglePlayVersion(versionCode: Int(versionCode), versionName: nil)
    }

    static func parseVersion(from data: Data) throws -> GooglePlayVersion {
        let wrapper = try GooglePlay_DFE_ResponseWrapper(googlePlayBody: data)
        if let parsed = version(from: wrapper.payload?.detailsResponse?.docV2) {
            return parsed
        }
        if let doc = wrapper.payload?.bulkDetailsResponse?.entry.compactMap(\.doc).first,
           let parsed = version(from: doc) {
            return parsed
        }

        throw GooglePlayError.versionCodeMissing(
            "Google Play response did not contain appDetails.versionCode. \(wrapper.googlePlayDiagnosticSummary)"
        )
    }

    private static func version(from doc: GooglePlay_DFE_DocV2?) -> GooglePlayVersion? {
        guard let appDetails = doc?.details?.appDetails,
              let versionCode = appDetails.versionCode ?? appDetails.file.compactMap(\.versionCode).max() else {
            return nil
        }
        return GooglePlayVersion(
            versionCode: Int(versionCode),
            versionName: appDetails.versionString.isEmpty ? nil : appDetails.versionString
        )
    }
}
