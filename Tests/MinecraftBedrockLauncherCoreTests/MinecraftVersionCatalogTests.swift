import Foundation
import XCTest
@testable import MinecraftBedrockLauncherCore

final class MinecraftVersionCatalogTests: XCTestCase {
    func testVersionListLeavesOutBetasAndOffersOnlyNewerUnverifiedVersions() throws {
        let releases = try MinecraftVersionCatalog.releases(
            fromVersionDB: Data(#"[[10,"1.0",0],[20,"1.1",0],[25,"1.2-beta",1],[30,"1.3",0]]"#.utf8)
        )
        XCTAssertEqual(releases.map(\.versionCode), [10, 20, 30])

        let supported = [SupportedMinecraftVersion(versionName: "1.1", versionCode: 20)]
        XCTAssertEqual(
            MinecraftVersionCatalog.listings(supported: supported, releases: releases, includesUnsupported: true).map(\.versionCode),
            [30, 20]
        )
        XCTAssertEqual(
            MinecraftVersionCatalog.listings(supported: supported, releases: releases, includesUnsupported: false).map(\.versionCode),
            [20]
        )
    }
}
