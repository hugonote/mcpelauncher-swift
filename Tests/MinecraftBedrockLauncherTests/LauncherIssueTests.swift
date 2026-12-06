import Foundation
import XCTest
@testable import MinecraftBedrockLauncher
import MinecraftBedrockLauncherCore

final class LauncherIssueTests: XCTestCase {
    func testErrorsMapToTheScreenTheUserShouldSee() {
        XCTAssertEqual(LauncherIssue(error: URLError(.notConnectedToInternet)), .networkUnavailable)
        XCTAssertEqual(LauncherIssue(error: URLError(.timedOut)), .connectionInterrupted)
        XCTAssertEqual(LauncherIssue(error: LauncherError.minecraftNotOwned), .minecraftNotOwned)
        XCTAssertEqual(LauncherIssue(error: LauncherError.modInstallFailed("The mod was not found")), .generic)
        XCTAssertEqual(LauncherIssue(message: "mcpelauncher-ui-qt: no such file or directory"), .bundledHelperMissing)
    }
}
