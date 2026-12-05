import Foundation

enum PrimaryAction: Equatable {
    case signIn
    case signInAgain
    case switchAccount
    case downloadRuntime
    case update
    case downgrade
    case play
    case retry
    case check
    case download

    var title: String {
        switch self {
        case .signIn, .signInAgain: "Sign In"
        case .switchAccount: "Switch Account"
        case .downloadRuntime, .download: "Download"
        case .update: "Update"
        case .downgrade: "Downgrade"
        case .play: "Play"
        case .retry: "Retry"
        case .check: "Check"
        }
    }

    var systemImage: String {
        switch self {
        case .signIn, .signInAgain, .switchAccount: "person.crop.circle.badge.plus"
        case .downloadRuntime, .update, .downgrade, .download: "arrow.down.circle"
        case .play: "play.fill"
        case .retry, .check: "arrow.clockwise"
        }
    }
}

extension LauncherViewModel {
    var isPurchaseRequired: Bool {
        guard credential != nil,
              downloadState.phase == .failed else {
            return false
        }
        return activeIssue == .minecraftNotOwned
    }

    var needsCredentialRefresh: Bool {
        guard credential != nil,
              downloadState.phase == .failed else {
            return false
        }
        return activeIssue == .googlePlayCredentialRequiresSignIn
    }

    var shouldFocusRuntime: Bool {
        !isRuntimeReady
            && !isRuntimeBusy
            && canDownloadRuntime
    }

    var isMinecraftUpdateAvailable: Bool {
        guard credential != nil,
              let latest = latestVersion,
              let installed = selectedVersion else {
            return false
        }
        return installed.versionCode != latest.versionCode
    }

    var shouldShowPlaySideButton: Bool {
        canUseSelectedVersion
            && isRuntimeReady
            && primaryAction != .play
            && (isMinecraftUpdateAvailable || downloadState.phase == .failed)
    }

    var primaryAction: PrimaryAction {
        if needsCredentialRefresh {
            return .signInAgain
        }
        if isPurchaseRequired {
            return .switchAccount
        }
        if shouldFocusRuntime {
            return .downloadRuntime
        }
        if isMinecraftUpdateAvailable, let installed = selectedVersion, let latest = latestVersion {
            return latest.versionCode < installed.versionCode ? .downgrade : .update
        }
        if canUseSelectedVersion {
            return isRuntimeReady ? .play : .downloadRuntime
        }
        if credential == nil {
            return .signIn
        }
        if downloadState.phase == .failed {
            return .retry
        }
        return canDownloadRuntime ? .download : .check
    }

    func runPrimaryAction() async {
        switch primaryAction {
        case .signInAgain, .switchAccount:
            signOut()
            showingLogin = true
        case .signIn:
            showingLogin = true
        case .downloadRuntime:
            startRuntimeInstall()
        case .update, .downgrade, .download:
            startDownloadAndInstallLatest()
        case .play:
            await playSelected(captureLog: false)
        case .check:
            await fetchLatest()
        case .retry:
            if canDownloadRuntime {
                startDownloadAndInstallLatest()
            } else {
                await fetchLatest()
            }
        }
    }
}
