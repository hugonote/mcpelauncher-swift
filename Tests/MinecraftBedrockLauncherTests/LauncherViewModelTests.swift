import Combine
import Foundation
import XCTest
@testable import MinecraftBedrockLauncher
import MinecraftBedrockLauncherCore

@MainActor
final class LauncherViewModelTests: XCTestCase {
    private var temporaryURL: URL!

    override func setUp() async throws {
        temporaryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("LauncherViewModelTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: temporaryURL)
    }

    func testCancelledRuntimeCannotRestartFromLateProgress() {
        let model = makeModel()
        model.hasVerifiedMinecraftAccess = true
        let cancelled = UUID()
        model.activeRuntimeUpdateID = cancelled
        model.runtimeState = RuntimeState(phase: .downloading)
        model.cancelRuntimeDownload()

        let completed = DownloadProgress(bytesReceived: 100, totalBytes: 100)
        model.updateRuntimeDownloadProgress(completed, updateID: cancelled)
        XCTAssertEqual(model.runtimeState.phase, .missing)
        XCTAssertEqual(model.primaryAction, .downloadRuntime)
        XCTAssertEqual(model.primaryAction.title, "Download")
        XCTAssertFalse(model.isRuntimeBusy)

        let retry = UUID()
        model.activeRuntimeUpdateID = retry
        model.runtimeState = RuntimeState(phase: .downloading)
        model.updateRuntimeDownloadProgress(completed, updateID: cancelled)
        XCTAssertEqual(model.runtimeState.phase, .downloading)
        model.updateRuntimeDownloadProgress(completed, updateID: retry)
        XCTAssertEqual(model.runtimeState.phase, .installing)
    }

    func testExistingWorldsAreProtectedBeforeFirstRecordedLaunch() throws {
        let model = makeModel()
        let game = InstalledVersion(versionName: "1.0", versionCode: 100, installPath: temporaryURL)
        XCTAssertNotEqual(model.worldBackupPolicy(for: game, lastLaunchedVersionCode: 0), .all)
        try FileManager.default.createDirectory(at: model.paths.minecraftWorldsURL, withIntermediateDirectories: true)
        XCTAssertEqual(model.worldBackupPolicy(for: game, lastLaunchedVersionCode: 0), .all)
        XCTAssertEqual(model.worldBackupPolicy(for: game, lastLaunchedVersionCode: 200), .all)
        XCTAssertNotEqual(model.worldBackupPolicy(for: game, lastLaunchedVersionCode: 100), .all)
    }

    func testCancelledVersionCheckDoesNotStayBusy() async {
        let model = makeModel(credential: GoogleCredential(email: "player@example.com", masterToken: "token"))
        var task: Task<Void, Never>?
        let observer = model.$downloadState.sink { state in
            if state.phase == .fetchingLatest {
                task?.cancel()
            }
        }
        task = Task { await model.fetchLatest() }
        await task?.value
        observer.cancel()

        XCTAssertFalse(model.isGooglePlayBusy)
    }

    func testCancelledSignInIsNotShownAsFailure() async {
        let model = makeModel()
        var task: Task<Bool, Never>?
        let observer = model.$downloadState.sink { state in
            if state.phase == .authenticating {
                task?.cancel()
            }
        }
        task = Task { await model.completeLogin(email: "player@example.com", userID: "1", oauthToken: "token") }
        let succeeded = await task?.value
        observer.cancel()

        XCTAssertEqual(succeeded, false)
        XCTAssertNil(model.errorText)
        XCTAssertEqual(model.downloadState.phase, .idle)
    }

    func testOptionKeyCancelsQuickLaunchButStartupStillContinues() async {
        let model = makeModel()
        model.didStart = true
        model.beginQuickLaunch()

        await model.startQuickLaunchOrContinueStartup(isOptionPressed: true)

        XCTAssertFalse(model.isQuickLaunchActive)
        XCTAssertTrue(model.didContinueStartupAfterWindowReveal)
    }

    func testTouchBarShowsOnePlayButtonAfterFailedLaunch() {
        let model = makeModelWithInstalledGame()
        model.downloadState = DownloadState(phase: .failed)

        let state = LauncherTouchBarState(model: model)

        XCTAssertEqual(state.primaryTitle, "Play")
        XCTAssertFalse(state.isPlaySideVisible)
    }

    func testTouchBarKeepsPlayNextToSignInWhenAnUpdateFailed() {
        let model = makeModelWithInstalledGame(
            credential: GoogleCredential(email: "player@example.com", masterToken: "token")
        )
        model.latestVersion = SupportedMinecraftVersion(versionName: "2.0", versionCode: 2)
        model.downloadState = DownloadState(phase: .failed)
        model.show(LauncherError.googlePlayCredentialRequiresSignIn)

        let state = LauncherTouchBarState(model: model)

        XCTAssertEqual(state.primaryTitle, "Sign In…")
        XCTAssertTrue(state.isPlaySideVisible)
    }

    func testMainButtonSaysWhatAClickDoesWhenNoGameIsInstalled() {
        let model = makeModel()
        model.credential = GoogleCredential(email: "player@example.com", masterToken: "token")
        model.runtimeState = RuntimeState(phase: .ready)

        XCTAssertEqual(model.primaryAction, .check)

        model.hasVerifiedMinecraftAccess = true
        XCTAssertEqual(model.primaryAction, .download)
    }

    private func makeModel(credential: GoogleCredential? = nil) -> LauncherViewModel {
        LauncherViewModel(
            paths: AppPaths(baseURL: temporaryURL),
            credentialStore: StubCredentialStore(credential: credential)
        )
    }

    private func makeModelWithInstalledGame(credential: GoogleCredential? = nil) -> LauncherViewModel {
        let model = makeModel(credential: credential)
        model.credential = credential
        model.selectedVersion = InstalledVersion(versionName: "1.0", versionCode: 1, installPath: temporaryURL)
        model.runtimeState = RuntimeState(phase: .ready)
        return model
    }
}

private struct StubCredentialStore: CredentialStore {
    var credential: GoogleCredential?

    func loadCredential() throws -> GoogleCredential? { credential }
    func saveCredential(_ credential: GoogleCredential) throws {}
    func clearCredential() throws {}
}
