import GooglePlayAPI
import XCTest
@testable import MinecraftBedrockLauncherCore

final class MinecraftGooglePlayClientTests: XCTestCase {
    func testGooglePlayErrorsMapToTheLauncherErrorsTheViewModelActsOn() {
        func map(_ error: GooglePlayError) -> LauncherError {
            MinecraftGooglePlayClient.mapGooglePlayError(error)
        }

        XCTAssertEqual(map(.noEntitlement(packageName: "p")), .minecraftNotOwned)
        XCTAssertEqual(map(.httpStatus(code: 401, body: "DF-DFERH-01")), .googlePlayCredentialRequiresSignIn)
        guard case .googlePlayRetrievalFailed = map(.invalidResponse("displayError=Error. DF-DFERH-01")) else {
            return XCTFail("A DF-DFERH-01 answer must map to googlePlayRetrievalFailed.")
        }
        guard case .googlePlayFailed = map(.httpStatus(code: 500, body: "try later")) else {
            return XCTFail("Other failures must stay googlePlayFailed.")
        }
    }

    func testSavedSignInKeepsItsKeychainFormat() throws {
        let saved = """
        {"email":"player@example.com","masterToken":"m","userID":"1",
         "finskyCredential":{"email":"player@example.com","masterToken":"m","authCookie":"c",
           "device":{"androidID":1,"securityToken":2,"serial":"s","macAddress":"aa","meid":"1"}}}
        """
        let credential = try JSONDecoder().decode(GoogleCredential.self, from: Data(saved.utf8))

        XCTAssertEqual(credential.googlePlayCredential?.authCookie, "c")
        let encoded = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(credential)) as? [String: Any])
        XCTAssertEqual(Set(encoded.keys), ["email", "masterToken", "finskyCredential"])
    }
}
