import Foundation

struct GooglePlayCheckinService: Sendable {
    let transport: any GooglePlayHTTPTransport

    func checkin(
        _ state: GooglePlayDeviceState,
        accountEmail: String?,
        authCookie: String?
    ) async throws -> GooglePlayDeviceState {
        let message = makeCheckinRequest(
            state: state,
            accountEmail: accountEmail,
            authCookie: authCookie
        )

        let body = try GooglePlayGzip.compress(message.serializedData())
        let request = GooglePlayHTTPRequest(
            method: .post,
            url: GooglePlayEndpoints.checkinURL,
            headers: [
                "Content-Type": "application/x-protobuffer",
                "Content-Encoding": "gzip",
                "Accept-Encoding": "gzip",
                "User-Agent": GooglePlayHeaders.checkinUserAgent(device: state)
            ],
            body: body
        )
        let response = try await transport.send(request)
        try GooglePlayError.throwIfNeeded(response)

        guard !response.body.isEmpty else {
            throw GooglePlayError.invalidResponse("Checkin response was empty.")
        }

        let checkedIn = try GooglePlay_GSF_AndroidCheckinResponse(googlePlayBody: response.body)
        guard checkedIn.androidID != nil, checkedIn.securityToken != nil else {
            throw GooglePlayError.invalidResponse("Checkin response did not contain androidId/securityToken.")
        }

        return state.applying(checkin: checkedIn)
    }

    private func makeCheckinRequest(
        state: GooglePlayDeviceState,
        accountEmail: String?,
        authCookie: String?
    ) -> GooglePlay_GSF_AndroidCheckinRequest {
        var request = GooglePlay_GSF_AndroidCheckinRequest()
        request.version = 3
        request.fragment = 0
        request.locale = state.locale
        request.timeZone = state.timeZone
        request.loggingID = state.loggingID
        request.serialNumber = state.serial
        request.meid = state.meid

        if !state.macAddress.isEmpty {
            request.macAddress = [state.macAddress]
            request.macAddressType = ["wifi"]
        }
        if let accountEmail, let authCookie, !accountEmail.isEmpty, !authCookie.isEmpty {
            request.accountCookie = ["[\(accountEmail)]", authCookie]
        }

        var checkin = GooglePlay_GSF_AndroidCheckinProto()
        checkin.deviceType = 3
        checkin.voiceCapable = false
        checkin.userNumber = 0
        checkin.roaming = "WIFI::"
        checkin.lastCheckinMsec = 0
        var event = GooglePlay_GSF_AndroidEventProto()
        event.tag = "event_log_start"
        event.timeMsec = Int64(Date().timeIntervalSince1970 * 1000) - 60_000
        checkin.event = [event]
        checkin.build = buildProto(from: state)
        request.checkin = checkin

        request.deviceConfiguration = GooglePlayDeviceConfiguration.proto(from: state)
        return request
    }

    private func buildProto(from state: GooglePlayDeviceState) -> GooglePlay_GSF_AndroidBuildProto {
        var build = GooglePlay_GSF_AndroidBuildProto()
        build.id = state.buildFingerprint
        build.product = state.product
        build.carrier = state.manufacturer
        build.bootloader = "unknown"
        build.client = "android-google"
        build.timestamp = 1_480_546_800
        build.googleServices = 251_333_035
        build.device = state.device
        build.sdkVersion = Int32(state.sdkVersion)
        build.model = state.model
        build.manufacturer = state.manufacturer
        build.buildProduct = state.product
        build.otaInstalled = false
        return build
    }

}

private extension GooglePlayDeviceState {
    func applying(checkin response: GooglePlay_GSF_AndroidCheckinResponse) -> GooglePlayDeviceState {
        var state = self
        state.androidID = response.androidID ?? androidID
        state.securityToken = response.securityToken ?? securityToken
        if !response.deviceDataVersionInfo.isEmpty {
            state.consistencyToken = Data(response.deviceDataVersionInfo.utf8)
            state.deviceDataVersionInfo = response.deviceDataVersionInfo
        }
        return state
    }
}
