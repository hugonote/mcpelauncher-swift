import Foundation

struct GooglePlayBootstrapService: Sendable {
    let transport: any GooglePlayHTTPTransport

    func bootstrap(credential: GooglePlayCredential) async throws -> GooglePlayCredential {
        if credential.device.isDFEBootstrapped {
            return credential
        }

        var device = credential.device
        var prepared = credential
        try await fetchUserSettings(credential: prepared)

        var toc = try await fetchToc(credential: prepared)
        if !toc.cookie.isEmpty {
            device.dfeTocCookie = toc.cookie
            prepared.device = device
        }

        let uploadToken = try await uploadDeviceConfig(credential: prepared)
        device.dfeDeviceConfigToken = uploadToken
        device.deviceConfigProfileVersion = GooglePlayDeviceDefaults.deviceConfigProfileVersion
        prepared.device = device

        toc = try await fetchToc(credential: prepared)
        if !toc.cookie.isEmpty {
            device.dfeTocCookie = toc.cookie
            prepared.device = device
        }

        if !toc.tosToken.isEmpty {
            try await acceptTos(token: toc.tosToken, credential: prepared)
        }

        return prepared
    }

    private func fetchUserSettings(credential: GooglePlayCredential) async throws {
        let request = GooglePlayHTTPRequest(
            method: .get,
            url: GooglePlayEndpoints.userSettingsURL,
            headers: GooglePlayHeaders.dfeHeaders(credential: credential)
        )
        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response)
    }

    private func fetchToc(credential: GooglePlayCredential) async throws -> GooglePlay_DFE_TocResponse {
        let request = GooglePlayHTTPRequest(
            method: .get,
            url: GooglePlayEndpoints.tocURL,
            headers: GooglePlayHeaders.dfeHeaders(
                credential: credential,
                includeDeviceConfigToken: true
            )
        )
        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response)

        let wrapper = try GooglePlay_DFE_ResponseWrapper(googlePlayBody: response.body)
        guard let toc = wrapper.payload?.tocResponse else {
            throw GooglePlayError.invalidResponse(
                "Google Play response did not contain tocResponse. \(wrapper.googlePlayDiagnosticSummary)"
            )
        }
        return toc
    }

    private func uploadDeviceConfig(credential: GooglePlayCredential) async throws -> String {
        let request = GooglePlayHTTPRequest.protobufPost(
            GooglePlayEndpoints.uploadDeviceConfigURL,
            body: try makeUploadDeviceConfigRequest(device: credential.device).serializedData(),
            credential: credential
        )
        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response)

        let wrapper = try GooglePlay_DFE_ResponseWrapper(googlePlayBody: response.body)
        guard let token = wrapper.payload?.uploadDeviceConfigResponse?.uploadDeviceConfigToken,
              !token.isEmpty else {
            throw GooglePlayError.invalidResponse(
                "Google Play response did not contain uploadDeviceConfigToken. \(wrapper.googlePlayDiagnosticSummary)"
            )
        }
        return token
    }

    private func acceptTos(token: String, credential: GooglePlayCredential) async throws {
        var headers = GooglePlayHeaders.dfeHeaders(credential: credential)
        headers["Content-Type"] = "application/x-www-form-urlencoded"
        let request = GooglePlayHTTPRequest(
            method: .post,
            url: GooglePlayEndpoints.acceptTosURL,
            headers: headers,
            body: GooglePlayForm.encode([
                ("toscme", "false"),
                ("tost", token)
            ])
        )
        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response)
    }

    private func makeUploadDeviceConfigRequest(device: GooglePlayDeviceState) -> GooglePlay_DFE_UploadDeviceConfigRequest {
        var short = GooglePlay_DFE_ShortDescription()
        short.brand = device.manufacturer
        short.fingerprint = device.buildFingerprint
        short.userCount = 1
        short.manufacturer = device.manufacturer

        var request = GooglePlay_DFE_UploadDeviceConfigRequest()
        request.deviceConfiguration = GooglePlayDeviceConfiguration.proto(from: device)
        request.manufacturer = device.manufacturer
        request.dataServiceSubscriber = GooglePlay_DFE_DataServiceSubscriber()
        request.shortDescription = short
        return request
    }
}
