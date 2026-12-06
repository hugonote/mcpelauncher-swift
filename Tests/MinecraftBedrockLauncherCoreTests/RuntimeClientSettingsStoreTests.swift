import Foundation
import XCTest
@testable import MinecraftBedrockLauncherCore

final class RuntimeClientSettingsStoreTests: XCTestCase {
    func testSettingsStoreChangesOnlyItsOwnLine() throws {
        let temp = try TemporaryDirectory()
        let store = RuntimeClientSettingsStore()
        let url = store.settingsURL(dataPath: temp.url)
        try "gamewindowwidth=1280\nenable_menubar=false\nvsync=true\n".write(to: url, atomically: true, encoding: .utf8)

        try store.setInGameStatusBarEnabled(true, dataPath: temp.url)
        try store.setFPSHUDVisibility(.inGame, dataPath: temp.url)

        XCTAssertEqual(
            try String(contentsOf: url, encoding: .utf8),
            "gamewindowwidth=1280\nenable_menubar=true\nvsync=true\nenable_fps_hud=2\n"
        )
        XCTAssertEqual(try store.inGameStatusBarEnabled(dataPath: temp.url), true)
        XCTAssertEqual(try store.fpsHUDVisibility(dataPath: temp.url), .inGame)
        XCTAssertEqual(try store.vSyncEnabled(dataPath: temp.url), true)
    }
}
