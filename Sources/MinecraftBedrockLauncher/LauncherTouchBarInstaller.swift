import AppKit
import SwiftUI

@MainActor
struct LauncherTouchBarInstaller: View {
    @ObservedObject var model: LauncherViewModel
    var onRetryCredentialAccess: @MainActor () -> Void
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        LauncherTouchBarConfigurator(
            configuration: LauncherTouchBarConfiguration(
                state: LauncherTouchBarState(model: model),
                onPrimary: performPrimaryAction,
                onPlay: playInstalled,
                onSignIn: showLogin,
                onCancel: cancelActiveWork,
                onSkipRuntimeUpdateCheck: skipRuntimeUpdateCheck,
                onSettings: { openSettings() },
                onOpenDataFolder: openDataFolder,
                onImportContent: importContent
            )
        )
    }

    private func performPrimaryAction() {
        if model.credentialAccessDenied {
            onRetryCredentialAccess()
            return
        }

        Task {
            await model.runPrimaryAction()
        }
    }

    private func playInstalled() {
        Task {
            await model.playSelected(captureLog: false)
        }
    }

    private func cancelActiveWork() {
        if model.downloadState.phase == .downloading {
            model.cancelDownload()
            return
        }
        if model.runtimeState.phase == .downloading {
            model.cancelRuntimeDownload()
        }
    }

    private func skipRuntimeUpdateCheck() {
        model.skipRuntimeUpdateCheck()
    }

    private func showLogin() {
        model.showingLogin = true
    }

    private func openDataFolder() {
        NSWorkspace.shared.open(model.dataFolderURL)
    }

    private func importContent() {
        ContentImportOpenFileQueue.shared.requestOpenPanel()
    }
}
