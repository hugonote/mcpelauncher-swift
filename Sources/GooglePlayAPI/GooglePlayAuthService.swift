import Foundation

struct GooglePlayAuthTokens: Sendable, Equatable {
    var email: String?
    var masterToken: String
    var authCookie: String
}

struct GooglePlayAuthService: Sendable {
    let transport: any GooglePlayHTTPTransport

    func exchangeAccessToken(
        accessToken: String,
        fallbackEmail: String?,
        device: GooglePlayDeviceState
    ) async throws -> GooglePlayAuthTokens {
        let app = "com.google.android.gsf"
        let body = authBody(
            token: accessToken,
            email: fallbackEmail,
            service: "ac2dm",
            app: app,
            clientSignature: "61ed377e85d386a8dfee6b864bd85b0bfaa5af81",
            device: device,
            isAccessToken: true
        )

        let request = GooglePlayHTTPRequest(
            method: .post,
            url: GooglePlayEndpoints.authURL,
            headers: GooglePlayHeaders.authHeaders(device: device, app: app),
            body: body
        )
        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response)

        let fields = try parseAuthResponse(response.body)
        guard let masterToken = fields["Token"], !masterToken.isEmpty else {
            throw GooglePlayError.invalidAuthResponse("Access-token auth response did not contain Token.")
        }
        guard let authCookie = fields["Auth"], !authCookie.isEmpty else {
            throw GooglePlayError.invalidAuthResponse("Access-token auth response did not contain Auth.")
        }

        return GooglePlayAuthTokens(
            email: fields["Email"] ?? fallbackEmail,
            masterToken: masterToken,
            authCookie: authCookie
        )
    }

    func requestAndroidMarketAuth(
        email: String?,
        masterToken: String,
        device: GooglePlayDeviceState
    ) async throws -> String {
        let app = "com.android.vending"
        let request = GooglePlayHTTPRequest(
            method: .post,
            url: GooglePlayEndpoints.authURL,
            headers: GooglePlayHeaders.authHeaders(device: device, app: app),
            body: authBody(
                token: masterToken,
                email: email,
                service: "androidmarket",
                app: app,
                clientSignature: "38918a453d07199354f8b19af05ec6562ced5788",
                device: device,
                isAccessToken: false
            )
        )
        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response)

        let fields = try parseAuthResponse(response.body)
        guard let auth = fields["Auth"], !auth.isEmpty else {
            throw GooglePlayError.invalidAuthResponse("androidmarket auth response did not contain Auth.")
        }
        return auth
    }

    private func authBody(
        token: String,
        email: String?,
        service: String,
        app: String,
        clientSignature: String,
        device: GooglePlayDeviceState,
        isAccessToken: Bool
    ) -> Data {
        GooglePlayForm.encode([
            ("accountType", "HOSTED_OR_GOOGLE"),
            ("Token", token),
            ("ACCESS_TOKEN", isAccessToken ? "1" : nil),
            ("Email", email),
            ("add_account", isAccessToken ? "1" : nil),
            ("check_email", !isAccessToken && email != nil ? "1" : nil),
            ("androidId", device.androidID == 0 ? nil : device.androidIDHex),
            ("has_permission", "1"),
            ("service", service),
            ("source", "android"),
            ("app", app),
            ("device_country", device.country),
            ("lang", device.locale),
            ("sdk_version", String(device.sdkVersion)),
            ("client_sig", clientSignature),
            ("system_partition", "1"),
            ("droidguard_results", "null")
        ])
    }

    func parseAuthResponse(_ data: Data) throws -> [String: String] {
        let fields = GooglePlayKeyValue.parse(data: data)
        guard !fields.isEmpty else {
            throw GooglePlayError.invalidAuthResponse("Auth response was empty or malformed.")
        }
        return fields
    }
}
