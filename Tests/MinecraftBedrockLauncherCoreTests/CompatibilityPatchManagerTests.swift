import Foundation
import XCTest
@testable import MinecraftBedrockLauncherCore

final class CompatibilityPatchManagerTests: XCTestCase {
    func testPatchReleaseIsTheBuildThatSupportsTheNewestMinecraft() throws {
        let entries = try JSONDecoder().decode([ModDBEntry].self, from: Data("""
        [{"name": "mcpelauncher-updates", "description": "", "url": "", "versions": [
          {"version": "new", "assets": {"arm64-v8a": "https://example.com/new.zip"},
           "extraVersions": [{"version_name": "1.26.1", "codes": {"arm64-v8a": 30, "x86_64": 31}}],
           "provides": {"x": {"extraVersions": [{"version_name": "1.26.0", "codes": {"arm64-v8a": 20}}]}}},
          {"version": "old", "assets": {"arm64-v8a": "https://example.com/old.zip"},
           "extraVersions": [{"version_name": "1.25.0", "codes": {"arm64-v8a": 10}}]},
          {"version": "intel", "assets": {"x86_64": "https://example.com/intel.zip"},
           "extraVersions": [{"version_name": "1.27.0", "codes": {"x86_64": 99}}]}
        ]}]
        """.utf8))

        let release = try CompatibilityPatchManager.patchRelease(from: entries)

        XCTAssertEqual(release.assetURL.lastPathComponent, "new.zip")
        XCTAssertEqual(release.supportedVersions.map(\.versionCode), [20, 30])
    }
}
