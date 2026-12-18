import FinskyKit
import XCTest
@testable import MinecraftBedrockLauncherCore

final class MinecraftGooglePlayClientTests: XCTestCase {
    func testFinskyErrorsMapToTheLauncherErrorsTheViewModelActsOn() {
        func map(_ error: FinskyError) -> LauncherError {
            MinecraftGooglePlayClient.mapFinskyError(error)
        }

        XCTAssertEqual(map(.notOwned(packageName: "p")), .minecraftNotOwned)
        XCTAssertEqual(map(.notPurchased(packageName: "p")), .minecraftNotOwned)
        XCTAssertEqual(map(.unavailable(packageName: "p", message: "deliveryResponse(status=2)")), .minecraftNotOwned)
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
        let credential = try KeychainCredentialStore.decodeCredential(Data(saved.utf8))
        XCTAssertEqual(credential.googlePlayCredential?.userID, "1")
        let withoutID = saved.replacingOccurrences(of: #","userID":"1""#, with: "")
        let migrated = try KeychainCredentialStore.decodeCredential(Data(withoutID.utf8))
        XCTAssertEqual(migrated.googlePlayCredential?.userID, "")
        XCTAssertEqual(migrated.googlePlayCredential?.authCookie, "c")

        XCTAssertEqual(credential.googlePlayCredential?.authCookie, "c")
        let data = try JSONEncoder().encode(credential)
        XCTAssertEqual(try KeychainCredentialStore.decodeCredential(data), credential)
        let encoded = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(encoded.keys), ["email", "masterToken", "finskyCredential"])
    }
}
