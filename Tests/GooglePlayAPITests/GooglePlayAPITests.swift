import Foundation
import CryptoKit
import XCTest
@testable import GooglePlayAPI

final class GooglePlayAPITests: XCTestCase {
    func testAuthParsesTokenAndFormsAccessTokenRequest() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: Data("Email=user@example.com\nToken=master-token\nAuth=ac2dm-cookie\n".utf8)
        ))
        let service = GooglePlayAuthService(transport: transport)

        let tokens = try await service.exchangeAccessToken(
            accessToken: "access token",
            fallbackEmail: "user@example.com",
            device: .fixture
        )

        XCTAssertEqual(tokens.email, "user@example.com")
        XCTAssertEqual(tokens.masterToken, "master-token")
        XCTAssertEqual(tokens.authCookie, "ac2dm-cookie")

        let requests = await transport.recordedRequests()
        let request = try XCTUnwrap(requests.first)
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.url, GooglePlayEndpoints.authURL)
        XCTAssertEqual(request.headers["Content-Type"], "application/x-www-form-urlencoded")
        XCTAssertEqual(request.headers["app"], "com.google.android.gsf")

        let body = try XCTUnwrap(String(data: try XCTUnwrap(request.body), encoding: .utf8))
        XCTAssertTrue(body.contains("Token=access+token"))
        XCTAssertTrue(body.contains("ACCESS_TOKEN=1"))
        XCTAssertTrue(body.contains("service=ac2dm"))
        XCTAssertTrue(body.contains("androidId=0123456789abcdef"))
        XCTAssertTrue(body.contains("sdk_version=36"))
        XCTAssertTrue(body.contains("client_sig=61ed377e85d386a8dfee6b864bd85b0bfaa5af81"))
        XCTAssertTrue(body.contains("droidguard_results=null"))
    }

    func testAndroidMarketAuthParsesAuthCookie() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: Data("Auth=androidmarket-cookie\n".utf8)
        ))
        let service = GooglePlayAuthService(transport: transport)

        let cookie = try await service.requestAndroidMarketAuth(
            email: "user@example.com",
            masterToken: "master-token",
            device: .fixture
        )

        XCTAssertEqual(cookie, "androidmarket-cookie")
        let requests = await transport.recordedRequests()
        let body = String(data: try XCTUnwrap(requests.first?.body), encoding: .utf8)
        XCTAssertTrue(try XCTUnwrap(body).contains("service=androidmarket"))
        XCTAssertTrue(try XCTUnwrap(body).contains("Token=master-token"))
        XCTAssertTrue(try XCTUnwrap(body).contains("client_sig=38918a453d07199354f8b19af05ec6562ced5788"))
    }

    func testCheckinPostsProtobufAndAppliesServerTokens() async throws {
        var returned = GooglePlay_GSF_AndroidCheckinResponse()
        returned.androidID = 0xfedcba9876543210
        returned.securityToken = 0x8877665544332211
        returned.deviceDataVersionInfo = "server-consistency-token"

        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try returned.serializedData()
        ))
        let service = GooglePlayCheckinService(transport: transport)

        let state = try await service.checkin(
            .fixture,
            accountEmail: "user@example.com",
            authCookie: "ac2dm-cookie"
        )

        XCTAssertEqual(state.androidID, 0xfedcba9876543210)
        XCTAssertEqual(state.securityToken, 0x8877665544332211)
        XCTAssertEqual(state.loggingID, GooglePlayDeviceState.fixture.loggingID)
        XCTAssertEqual(state.deviceDataVersionInfo, "server-consistency-token")

        let requests = await transport.recordedRequests()
        let request = try XCTUnwrap(requests.first)
        XCTAssertEqual(request.url, GooglePlayEndpoints.checkinURL)
        XCTAssertEqual(request.headers["Content-Type"], "application/x-protobuffer")
        XCTAssertEqual(request.headers["Content-Encoding"], "gzip")
        XCTAssertEqual(request.headers["Accept-Encoding"], "gzip")

        let body = try GooglePlayGzip.decompress(try XCTUnwrap(request.body))
        let decoded = try GooglePlay_GSF_AndroidCheckinRequest(serializedBytes: body)
        XCTAssertEqual(decoded.loggingID, Optional(GooglePlayDeviceState.fixture.loggingID))
        XCTAssertEqual(decoded.version, 3 as Int32)
        XCTAssertEqual(decoded.fragment, 0 as Int32)
        XCTAssertEqual(decoded.accountCookie, ["[user@example.com]", "ac2dm-cookie"])
        XCTAssertEqual(decoded.deviceConfiguration?.nativePlatform.first, "arm64-v8a")
        XCTAssertEqual(decoded.checkin?.build?.sdkVersion, 36 as Int32)
    }

    func testLatestBuildsDFERequestAndParsesResponseWrapper() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try detailsResponse(
                packageName: "com.mojang.minecraftpe",
                versionCode: 840626000,
                versionString: "1.20.81.01"
            )
        ))
        let service = GooglePlayAPIService(transport: transport)

        let version = try await service.latest(
            packageName: "com.mojang.minecraftpe",
            credential: .fixture
        )

        XCTAssertEqual(version.versionCode, 840626000)
        XCTAssertEqual(version.versionName, "1.20.81.01")

        let requests = await transport.recordedRequests()
        let request = try XCTUnwrap(requests.first)
        XCTAssertEqual(request.url.path, "/fdfe/details")
        XCTAssertEqual(request.headers["Authorization"], "GoogleLogin auth=androidmarket-cookie")
        XCTAssertEqual(request.headers["Accept"], "application/x-protobuf")
        XCTAssertEqual(request.headers["X-DFE-Device-Checkin-Consistency-Token"], "fixture-token")
        XCTAssertEqual(request.headers["X-DFE-Cookie"], "fixture-toc-cookie")
        XCTAssertNil(request.headers["X-DFE-Device-Config-Token"])
        XCTAssertEqual(request.queryValue("doc"), "com.mojang.minecraftpe")
        XCTAssertTrue(try XCTUnwrap(request.headers["User-Agent"]).contains("supportedAbis=arm64-v8a;"))
    }

    func testLatestFallsBackToBulkDetailsWhenDetailsOmitsVersionCode() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try detailsResponse(packageName: "com.mojang.minecraftpe", versionCode: nil, versionString: "missing-version-code")
        ))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try bulkDetailsResponse(
                packageName: "com.mojang.minecraftpe",
                versionCode: 840626000,
                versionString: "1.20.81.01"
            )
        ))
        let service = GooglePlayAPIService(transport: transport)

        let version = try await service.latest(
            packageName: "com.mojang.minecraftpe",
            credential: .fixture
        )

        XCTAssertEqual(version.versionCode, 840626000)
        let requests = await transport.recordedRequests()
        XCTAssertEqual(requests.map(\.url.path), ["/fdfe/details", "/fdfe/bulkDetails"])
        let bulkRequest = try XCTUnwrap(requests.last)
        XCTAssertEqual(bulkRequest.method, .post)
        XCTAssertEqual(bulkRequest.headers["Content-Type"], "application/x-protobuf")
        XCTAssertEqual(bulkRequest.headers["X-DFE-Device-Config-Token"], "fixture-device-config-token")
        let body = try GooglePlay_DFE_BulkDetailsRequest(serializedBytes: try XCTUnwrap(bulkRequest.body))
        XCTAssertEqual(body.entry.first?.docid, "com.mojang.minecraftpe")
        XCTAssertEqual(body.entry.first?.includeDetails, true)
    }

    func testLatestFallsBackToDeliveryWhenDetailsAndBulkOmitVersionCode() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try detailsResponse(packageName: "com.mojang.minecraftpe", versionCode: nil, versionString: "missing-version-code")
        ))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try emptyBulkDetailsResponse()
        ))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try deliveryLatestResponse(versionCode: 840626000)
        ))
        let service = GooglePlayAPIService(transport: transport)

        let version = try await service.latest(
            packageName: "com.mojang.minecraftpe",
            credential: .fixture
        )

        XCTAssertEqual(version.versionCode, 840626000)
        XCTAssertNil(version.versionName)
        let requests = await transport.recordedRequests()
        XCTAssertEqual(requests.map(\.url.path), ["/fdfe/details", "/fdfe/bulkDetails", "/fdfe/delivery"])
        XCTAssertNil(requests.last?.queryValue("vc"))
        XCTAssertEqual(requests.last?.queryValues("fdcf"), ["1", "2"])
    }

    func testClientRetriesTransientGETFailuresForLatest() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(statusCode: 429, body: Data("busy".utf8)))
        await transport.enqueue(GooglePlayHTTPResponse(statusCode: 503, body: Data("try later".utf8)))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try detailsResponse(
                packageName: "com.mojang.minecraftpe",
                versionCode: 840626000,
                versionString: "1.20.81.01"
            )
        ))
        let client = GooglePlayClient(transport: transport)

        let version = try await client.latest(
            packageName: "com.mojang.minecraftpe",
            credential: .fixture
        )

        XCTAssertEqual(version.versionCode, 840626000)
        let requests = await transport.recordedRequests()
        XCTAssertEqual(requests.map(\.url.path), ["/fdfe/details", "/fdfe/details", "/fdfe/details"])
    }

    func testClientRetriesTransientGETFailuresForDelivery() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(statusCode: 500, body: Data("server error".utf8)))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try deliveryResponse(
                baseURL: "https://download.test/base.apk",
                splitID: "config.arm64_v8a",
                splitURL: "https://download.test/split.apk"
            )
        ))
        let client = GooglePlayClient(transport: transport)

        try await client.checkDownloadAccess(
            packageName: "com.mojang.minecraftpe",
            versionCode: 840626000,
            credential: .fixture
        )

        let requests = await transport.recordedRequests()
        XCTAssertEqual(requests.map(\.url.path), ["/fdfe/delivery", "/fdfe/delivery"])
    }

    func testClientAuthBootstrapsDFEState() async throws {
        var checkin = GooglePlay_GSF_AndroidCheckinResponse()
        checkin.androidID = GooglePlayDeviceState.fixture.androidID
        checkin.securityToken = GooglePlayDeviceState.fixture.securityToken
        checkin.deviceDataVersionInfo = "server-consistency-token"

        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: Data("Email=user@example.com\nToken=master-token\nAuth=ac2dm-cookie\n".utf8)
        ))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try checkin.serializedData()
        ))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: Data("Auth=androidmarket-cookie\n".utf8)
        ))
        await transport.enqueue(GooglePlayHTTPResponse(statusCode: 200))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try tocResponse(requiresUploadDeviceConfig: true, cookie: "initial-toc-cookie")
        ))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try uploadDeviceConfigResponse(token: "device-config-token")
        ))
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try tocResponse(
                requiresUploadDeviceConfig: false,
                cookie: "toc-cookie",
                tosToken: "tos-token"
            )
        ))
        await transport.enqueue(GooglePlayHTTPResponse(statusCode: 200))

        let client = GooglePlayClient(transport: transport)

        let credential = try await client.auth(
            accessToken: "access-token",
            fallbackEmail: "user@example.com"
        )

        XCTAssertEqual(credential.authCookie, "androidmarket-cookie")
        XCTAssertEqual(credential.device.dfeTocCookie, "toc-cookie")
        XCTAssertEqual(credential.device.dfeDeviceConfigToken, "device-config-token")

        let requests = await transport.recordedRequests()
        XCTAssertEqual(requests.map(\.url.path), [
            "/auth",
            "/checkin",
            "/auth",
            "/fdfe/userSettings",
            "/fdfe/toc",
            "/fdfe/uploadDeviceConfig",
            "/fdfe/toc",
            "/fdfe/acceptTos"
        ])
        let uploadRequest = try XCTUnwrap(requests.first { $0.url.path == "/fdfe/uploadDeviceConfig" })
        XCTAssertEqual(uploadRequest.headers["Content-Type"], "application/x-protobuf")
        XCTAssertEqual(uploadRequest.headers["X-DFE-Cookie"], "initial-toc-cookie")

        let uploadBody = try GooglePlay_DFE_UploadDeviceConfigRequest(
            serializedBytes: try XCTUnwrap(uploadRequest.body)
        )
        XCTAssertEqual(uploadBody.deviceConfiguration?.nativePlatform.first, "arm64-v8a")
        XCTAssertEqual(uploadBody.shortDescription?.fingerprint, GooglePlayDeviceDefaults.buildFingerprint)
        XCTAssertEqual(uploadBody.shortDescription?.userCount, 1 as Int32)

        let secondToc = requests.filter { $0.url.path == "/fdfe/toc" }[1]
        XCTAssertEqual(secondToc.headers["X-DFE-Device-Config-Token"], "device-config-token")

        let acceptTos = try XCTUnwrap(requests.first { $0.url.path == "/fdfe/acceptTos" })
        XCTAssertEqual(acceptTos.headers["X-DFE-Cookie"], "toc-cookie")
        XCTAssertNil(acceptTos.headers["X-DFE-Device-Config-Token"])
        let acceptBody = String(data: try XCTUnwrap(acceptTos.body), encoding: .utf8)
        XCTAssertEqual(acceptBody, "toscme=false&tost=tos-token")
    }

    func testDeliveryAndDownloadReturnBaseBeforeSplitsWithProgress() async throws {
        let transport = MockHTTPTransport()
        let base = Data("base".utf8)
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 200,
            body: try deliveryResponse(
                baseURL: "https://download.test/base.apk",
                splitID: "config.arm64_v8a",
                splitURL: "https://download.test/split.apk"
            )
        ))
        await transport.enqueueDownload(
            GooglePlayHTTPResponse(statusCode: 200, body: base),
            progressSteps: [
                MockDownloadProgressStep(
                    bytesReceived: 0,
                    totalBytesExpected: Int64(base.count)
                ),
                MockDownloadProgressStep(
                    bytesReceived: Int64(max(1, base.count / 2)),
                    totalBytesExpected: Int64(base.count),
                    delayNanoseconds: 1_100_000_000
                ),
                MockDownloadProgressStep(
                    bytesReceived: Int64(base.count),
                    totalBytesExpected: Int64(base.count)
                )
            ]
        )
        await transport.enqueueDownload(GooglePlayHTTPResponse(statusCode: 200, body: Data("split".utf8)))

        let client = GooglePlayClient(transport: transport)
        let directory = try temporaryDirectory()
        let progressBox = ProgressBox()

        let apks = try await client.download(
            packageName: "com.mojang.minecraftpe",
            versionCode: 840626000,
            credential: .fixture,
            outputDirectory: directory
        ) { progress in
            progressBox.append(progress)
        }

        XCTAssertEqual(apks.map(\.fileURL.lastPathComponent), [
            "com.mojang.minecraftpe-840626000-base.apk",
            "com.mojang.minecraftpe-840626000-split-config.arm64_v8a.apk"
        ])
        XCTAssertEqual(
            try Data(contentsOf: try XCTUnwrap(apks.first?.fileURL)),
            Data("base".utf8)
        )
        XCTAssertEqual(
            try Data(contentsOf: try XCTUnwrap(apks.last?.fileURL)),
            Data("split".utf8)
        )

        let requests = await transport.recordedRequests()
        XCTAssertEqual(requests.first?.queryValue("vc"), "840626000")
        XCTAssertEqual(requests.first?.queryValues("fdcf"), ["1", "2"])
        XCTAssertEqual(requests.dropFirst().map(\.url.absoluteString), [
            "https://download.test/base.apk",
            "https://download.test/split.apk"
        ])
        XCTAssertEqual(requests.dropFirst().first?.headers["Cookie"], "download=auth")
        XCTAssertEqual(requests.dropFirst().first?.headers["Accept-Encoding"], "identity")

        let progressEvents = progressBox.values
        XCTAssertTrue(progressEvents.contains { ($0.speedBytesPerSecond ?? 0) > 1 })
        XCTAssertTrue(progressEvents.contains { ($0.etaSeconds ?? 0) > 0 })
    }

    func testUnnamedSplitsGetUniqueOutputFileNames() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueueDownload(GooglePlayHTTPResponse(statusCode: 200, body: Data("base".utf8)))
        await transport.enqueueDownload(GooglePlayHTTPResponse(statusCode: 200, body: Data("split-a".utf8)))
        await transport.enqueueDownload(GooglePlayHTTPResponse(statusCode: 200, body: Data("split-b".utf8)))

        let directory = try temporaryDirectory()
        let files = [
            GooglePlayDeliveryFile(
                kind: .base,
                splitName: nil,
                downloadURL: URL(string: "https://download.test/base.apk")!
            ),
            GooglePlayDeliveryFile(
                kind: .split,
                splitName: nil,
                downloadURL: URL(string: "https://download.test/split-a.apk")!
            ),
            GooglePlayDeliveryFile(
                kind: .split,
                splitName: "",
                downloadURL: URL(string: "https://download.test/split-b.apk")!
            )
        ]

        let apks = try await GooglePlayDownloader(transport: transport).download(
            packageName: "com.mojang.minecraftpe",
            versionCode: 840626000,
            files: files,
            outputDirectory: directory,
            device: .fixture,
            progress: { _ in }
        )

        XCTAssertEqual(apks.map(\.fileURL.lastPathComponent), [
            "com.mojang.minecraftpe-840626000-base.apk",
            "com.mojang.minecraftpe-840626000-split-0.apk",
            "com.mojang.minecraftpe-840626000-split-1.apk"
        ])
        XCTAssertEqual(try Data(contentsOf: apks[1].fileURL), Data("split-a".utf8))
        XCTAssertEqual(try Data(contentsOf: apks[2].fileURL), Data("split-b".utf8))
    }

    func testDownloadFailureKeepsFilesThatFinished() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueueDownload(GooglePlayHTTPResponse(statusCode: 200, body: Data("new-base".utf8)))
        await transport.enqueueDownload(GooglePlayHTTPResponse(statusCode: 503, body: Data("try later".utf8)))

        let directory = try temporaryDirectory()
        let existingBaseURL = directory.appendingPathComponent(
            "com.mojang.minecraftpe-840626000-base.apk",
            isDirectory: false
        )
        try Data("old-base".utf8).write(to: existingBaseURL)

        let files = [
            GooglePlayDeliveryFile(
                kind: .base,
                splitName: nil,
                downloadURL: URL(string: "https://download.test/base.apk")!
            ),
            GooglePlayDeliveryFile(
                kind: .split,
                splitName: "config.arm64_v8a",
                downloadURL: URL(string: "https://download.test/split.apk")!
            )
        ]

        do {
            _ = try await GooglePlayDownloader(transport: transport).download(
                packageName: "com.mojang.minecraftpe",
                versionCode: 840626000,
                files: files,
                outputDirectory: directory,
                device: .fixture,
                progress: { _ in }
            )
            XCTFail("Expected HTTP 503 failure.")
        } catch let error as GooglePlayError {
            XCTAssertEqual(error, .httpStatus(code: 503, body: "try later"))
        }

        XCTAssertEqual(try Data(contentsOf: existingBaseURL), Data("new-base".utf8))
        XCTAssertEqual(
            try FileManager.default.contentsOfDirectory(atPath: directory.path),
            ["com.mojang.minecraftpe-840626000-base.apk"]
        )
    }

    func testDownloadReusesCompleteFileFromEarlierAttempt() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueueDownload(GooglePlayHTTPResponse(statusCode: 200, body: Data("split".utf8)))

        let directory = try temporaryDirectory()
        let existingBaseURL = directory.appendingPathComponent("com.mojang.minecraftpe-840626000-base.apk")
        try Data("base".utf8).write(to: existingBaseURL)
        try Data("spl".utf8).write(
            to: directory.appendingPathComponent("com.mojang.minecraftpe-840626000-split-config.arm64_v8a.apk")
        )

        let progressBox = ProgressBox()
        let apks = try await GooglePlayDownloader(transport: transport).download(
            packageName: "com.mojang.minecraftpe",
            versionCode: 840626000,
            files: [
                GooglePlayDeliveryFile(
                    kind: .base,
                    splitName: nil,
                    downloadURL: URL(string: "https://download.test/base.apk")!,
                    sizeBytes: 4,
                    sha256: sha256Base64URL("base")
                ),
                GooglePlayDeliveryFile(
                    kind: .split,
                    splitName: "config.arm64_v8a",
                    downloadURL: URL(string: "https://download.test/split.apk")!,
                    sizeBytes: 5
                )
            ],
            outputDirectory: directory,
            device: .fixture,
            progress: { progressBox.append($0) }
        )

        let requests = await transport.recordedRequests()
        XCTAssertEqual(requests.map(\.url.absoluteString), ["https://download.test/split.apk"])
        XCTAssertEqual(try Data(contentsOf: apks[0].fileURL), Data("base".utf8))
        XCTAssertEqual(try Data(contentsOf: apks[1].fileURL), Data("split".utf8))
        XCTAssertEqual(progressBox.values.last?.totalBytesReceived, 9)
        XCTAssertEqual(progressBox.values.last?.totalBytesExpected, 9)
    }

    func testDownloadRejectsAndRefetchesFilesThatDoNotMatchTheirSHA256() async throws {
        let directory = try temporaryDirectory()
        let finalURL = directory.appendingPathComponent("com.mojang.minecraftpe-840626000-base.apk")
        let file = GooglePlayDeliveryFile(
            kind: .base,
            splitName: nil,
            downloadURL: URL(string: "https://download.test/base.apk")!,
            sizeBytes: 4,
            sha256: sha256Base64URL("base")
        )
        func download(serving body: String) async throws -> [GooglePlayAPK] {
            let transport = MockHTTPTransport()
            await transport.enqueueDownload(GooglePlayHTTPResponse(statusCode: 200, body: Data(body.utf8)))
            return try await GooglePlayDownloader(transport: transport).download(
                packageName: "com.mojang.minecraftpe",
                versionCode: 840626000,
                files: [file],
                outputDirectory: directory,
                device: .fixture,
                progress: { _ in }
            )
        }

        do {
            _ = try await download(serving: "evil")
            XCTFail("A damaged download must fail.")
        } catch let error as GooglePlayError {
            guard case .invalidResponse = error else {
                return XCTFail("\(error)")
            }
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])

        try Data("evil".utf8).write(to: finalURL)
        _ = try await download(serving: "base")
        XCTAssertEqual(try Data(contentsOf: finalURL), Data("base".utf8))
    }

    func testHTTPErrorCarriesTheServersOwnMessage() throws {
        XCTAssertThrowsError(
            try GooglePlayError.throwIfNeeded(GooglePlayHTTPResponse(statusCode: 404, body: try serverErrorResponse("Item not found.")))
        ) { XCTAssertEqual($0 as? GooglePlayError, .httpStatus(code: 404, body: "Item not found.")) }

        let page = String(repeating: "x", count: 5_000)
        XCTAssertThrowsError(
            try GooglePlayError.throwIfNeeded(GooglePlayHTTPResponse(statusCode: 403, body: Data(page.utf8)))
        ) { XCTAssertEqual($0 as? GooglePlayError, .httpStatus(code: 403, body: String(page.prefix(200)))) }
    }

    func testUnreadableAnswerIsAGooglePlayError() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(statusCode: 200, body: Data("<html>Sorry</html>".utf8)))
        let client = GooglePlayClient(transport: transport)

        do {
            _ = try await client.latest(packageName: "com.mojang.minecraftpe", credential: .fixture)
            XCTFail("Expected the lookup to fail.")
        } catch let error as GooglePlayError {
            guard case .invalidResponse = error else {
                return XCTFail("\(error)")
            }
        }
    }

    func testSignInSavedByAnOlderBuildStillDecodes() throws {
        let saved = """
        {"email":"user@example.com","userID":"old-user-id","masterToken":"m","authCookie":"c",
         "device":{"androidID":1,"securityToken":2,"consistencyToken":"dG9rZW4=","dfeDeviceConfigToken":"t",
                   "deviceConfigProfileVersion":3,"serial":"s","macAddress":"aa","meid":"1"}}
        """
        let credential = try JSONDecoder().decode(GooglePlayCredential.self, from: Data(saved.utf8))

        XCTAssertEqual(credential.authCookie, "c")
        XCTAssertEqual(credential.device.dfeConsistencyToken, "token")
        XCTAssertTrue(credential.device.isDFEBootstrapped)
        XCTAssertEqual(credential.device.sdkVersion, GooglePlayDeviceDefaults.sdkVersion)
        XCTAssertEqual(
            try JSONDecoder().decode(GooglePlayCredential.self, from: JSONEncoder().encode(credential)),
            credential
        )
    }

    func testFallbackCacheServerComesFromTheLinkAndKeepsItsSignature() throws {
        let link = "https://rr1---sn-aaa-bbb.gvt1.com/play-apps-download-default/download/by-token/x"
            + "?mh=k1&mm=31,29&mn=sn-aaa-bbb,sn-ccc&expire=1&sparams=expire,ip&signature=A%2Bb%3D.c_d"
        let fallback = try XCTUnwrap(URL(string: link)?.googlePlayFallbackCacheServerURL)

        XCTAssertEqual(fallback.absoluteString, link.replacingOccurrences(of: "sn-aaa-bbb.gvt1", with: "sn-ccc.gvt1"))
        XCTAssertNil(URL(string: "https://rr1---sn-aaa-bbb.gvt1.com/x?mn=sn-aaa-bbb")?.googlePlayFallbackCacheServerURL)
        XCTAssertNil(URL(string: "https://play.googleapis.com/download/by-token/x?mn=sn-a,sn-b")?.googlePlayFallbackCacheServerURL)
    }

    func testServerRetrievalFailureIsRecognisedInLatestError() async throws {
        let body = try serverErrorResponse("Error retrieving information from server. DF-DFERH-01")

        let transport = MockHTTPTransport()
        for _ in 0..<3 {
            await transport.enqueue(GooglePlayHTTPResponse(statusCode: 200, body: body))
        }
        let client = GooglePlayClient(transport: transport)

        do {
            _ = try await client.latest(packageName: "com.mojang.minecraftpe", credential: .fixture)
            XCTFail("Expected the lookup to fail.")
        } catch let error as GooglePlayError {
            XCTAssertTrue(error.isServerRetrievalFailure, "\(error)")
        }
        XCTAssertFalse(GooglePlayError.httpStatus(code: 500, body: "try later").isServerRetrievalFailure)
    }

    func testCheckDownloadAccessMapsNoEntitlementToTypedError() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(
            statusCode: 403,
            body: Data("no entitlement for this account".utf8)
        ))
        let service = GooglePlayDeliveryService(transport: transport)

        do {
            _ = try await service.deliveryFiles(
                packageName: "com.example.locked",
                versionCode: 1,
                credential: .fixture
            )
            XCTFail("Expected noEntitlement error.")
        } catch let error as GooglePlayError {
            XCTAssertEqual(error, .noEntitlement(packageName: "com.example.locked"))
        }
    }

    func testCheckDownloadAccessPreservesAuthFailuresWithoutEntitlementBody() async throws {
        let transport = MockHTTPTransport()
        await transport.enqueue(GooglePlayHTTPResponse(statusCode: 403))
        let service = GooglePlayDeliveryService(transport: transport)

        do {
            _ = try await service.deliveryFiles(
                packageName: "com.example.locked",
                versionCode: 1,
                credential: .fixture
            )
            XCTFail("Expected httpStatus error.")
        } catch let error as GooglePlayError {
            XCTAssertEqual(error, .httpStatus(code: 403, body: nil))
        }
    }

    func testDeliveryStatusTwoWithoutDeliveryDataReportsNoEntitlement() async throws {
        do {
            _ = try GooglePlayDeliveryService.parseDelivery(
                from: deliveryPayload(status: 2, data: nil),
                packageName: "com.example.locked"
            )
            XCTFail("Expected noEntitlement error.")
        } catch let error as GooglePlayError {
            XCTAssertEqual(error, .noEntitlement(packageName: "com.example.locked"))
        }
    }

    func testDeliveryRejectsNonOkStatusEvenWhenPayloadHasDownloadData() async throws {
        var data = GooglePlay_DFE_AndroidAppDeliveryData()
        data.downloadURL = "https://download.test/base.apk"
        data.downloadSize = 4

        do {
            _ = try GooglePlayDeliveryService.parseDelivery(
                from: deliveryPayload(status: 2, data: data),
                packageName: "com.example.locked"
            )
            XCTFail("Expected unavailable error.")
        } catch let error as GooglePlayError {
            XCTAssertEqual(
                error,
                .unavailable(
                    packageName: "com.example.locked",
                    message: "payload: deliveryResponse(status=2, hasAppDeliveryData=true, additionalFileVersionCodes=none)"
                )
            )
        }
    }

}

private func wrapped(_ fill: (inout GooglePlay_DFE_Payload) -> Void) throws -> Data {
    var payload = GooglePlay_DFE_Payload()
    fill(&payload)

    var wrapper = GooglePlay_DFE_ResponseWrapper()
    wrapper.payload = payload
    return try wrapper.serializedData()
}

private func serverErrorResponse(_ message: String) throws -> Data {
    var commands = GooglePlay_DFE_ServerCommands()
    commands.displayErrorMessage = message

    var wrapper = GooglePlay_DFE_ResponseWrapper()
    wrapper.commands = commands
    return try wrapper.serializedData()
}

private func appDocument(packageName: String, versionCode: Int32?, versionString: String) -> GooglePlay_DFE_DocV2 {
    var app = GooglePlay_DFE_AppDetails()
    app.versionCode = versionCode
    app.versionString = versionString
    app.packageName = packageName

    var details = GooglePlay_DFE_DocumentDetails()
    details.appDetails = app

    var doc = GooglePlay_DFE_DocV2()
    doc.docid = packageName
    doc.backendDocid = packageName
    doc.details = details
    return doc
}

private func detailsResponse(packageName: String, versionCode: Int32?, versionString: String) throws -> Data {
    var response = GooglePlay_DFE_DetailsResponse()
    response.docV2 = appDocument(packageName: packageName, versionCode: versionCode, versionString: versionString)
    return try wrapped { $0.detailsResponse = response }
}

private func bulkDetailsResponse(packageName: String, versionCode: Int32, versionString: String) throws -> Data {
    var entry = GooglePlay_DFE_BulkDetailsEntry()
    entry.doc = appDocument(packageName: packageName, versionCode: versionCode, versionString: versionString)

    var bulk = GooglePlay_DFE_BulkDetailsResponse()
    bulk.entry = [entry]
    return try wrapped { $0.bulkDetailsResponse = bulk }
}

private func emptyBulkDetailsResponse() throws -> Data {
    var bulk = GooglePlay_DFE_BulkDetailsResponse()
    bulk.entry = [GooglePlay_DFE_BulkDetailsEntry()]
    return try wrapped { $0.bulkDetailsResponse = bulk }
}

private func deliveryPayload(status: Int32, data: GooglePlay_DFE_AndroidAppDeliveryData?) throws -> Data {
    var delivery = GooglePlay_DFE_DeliveryResponse()
    delivery.status = status
    delivery.appDeliveryData = data
    return try wrapped { $0.deliveryResponse = delivery }
}

private func deliveryLatestResponse(versionCode: Int32) throws -> Data {
    var file = GooglePlay_DFE_AppFileMetadata()
    file.versionCode = versionCode
    file.downloadURL = "https://download.test/base.apk"

    var data = GooglePlay_DFE_AndroidAppDeliveryData()
    data.additionalFile = [file]
    return try deliveryPayload(status: 1, data: data)
}

private func deliveryResponse(
    baseURL: String,
    splitID: String,
    splitURL: String
) throws -> Data {
    var cookie = GooglePlay_DFE_HTTPCookie()
    cookie.name = "download"
    cookie.value = "auth"

    var split = GooglePlay_DFE_SplitDeliveryData()
    split.id = splitID
    split.downloadURL = splitURL
    split.downloadSize = 5
    split.sha256 = sha256Base64URL("split")

    var data = GooglePlay_DFE_AndroidAppDeliveryData()
    data.downloadURL = baseURL
    data.downloadSize = 4
    data.downloadAuthCookie = [cookie]
    data.splitDeliveryData = [split]
    return try deliveryPayload(status: 1, data: data)
}

private func tocResponse(
    requiresUploadDeviceConfig: Bool,
    cookie: String,
    tosToken: String = ""
) throws -> Data {
    var toc = GooglePlay_DFE_TocResponse()
    toc.requiresUploadDeviceConfig = requiresUploadDeviceConfig
    toc.cookie = cookie
    toc.tosToken = tosToken
    return try wrapped { $0.tocResponse = toc }
}

private func uploadDeviceConfigResponse(token: String) throws -> Data {
    var response = GooglePlay_DFE_UploadDeviceConfigResponse()
    response.uploadDeviceConfigToken = token
    return try wrapped { $0.uploadDeviceConfigResponse = response }
}

private func sha256Base64URL(_ text: String) -> String {
    Data(SHA256.hash(data: Data(text.utf8))).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}

private extension GooglePlayDeviceState {
    static let fixture = GooglePlayDeviceState(
        androidID: 0x0123456789abcdef,
        securityToken: 0xfedcba9876543210,
        consistencyToken: Data("fixture-token".utf8),
        dfeTocCookie: "fixture-toc-cookie",
        dfeDeviceConfigToken: "fixture-device-config-token",
        serial: "ABC123",
        macAddress: "aa:bb:cc:dd:ee:ff",
        meid: "12345678901234"
    )
}

private extension GooglePlayCredential {
    static let fixture = GooglePlayCredential(
        email: "user@example.com",
        masterToken: "master-token",
        authCookie: "androidmarket-cookie",
        device: .fixture
    )
}

private extension GooglePlayHTTPRequest {
    func queryValue(_ name: String) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == name })?
            .value
    }

    func queryValues(_ name: String) -> [String] {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .filter { $0.name == name }
            .compactMap(\.value) ?? []
    }
}
