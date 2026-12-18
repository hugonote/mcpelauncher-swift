import Foundation
import MinecraftBedrockLauncherCore

extension LauncherViewModel {
    func loadStoredCredential() {
        do {
            credentialAccessDenied = false
            _ = try loadStoredCredentialIfNeeded()
        } catch KeychainError.accessDenied {
            credentialAccessDenied = true
            errorText = "Keychain access was denied."
        } catch {
            show(error)
        }
    }

    func retryStoredCredentialAccess(forQuickLaunch: Bool = false) async {
        didTryLoadingStoredCredential = false
        credentialAccessDenied = false
        clearMessages()
        if forQuickLaunch {
            beginQuickLaunch()
        }
        loadStoredCredential()
        if forQuickLaunch && canStartQuickLaunch {
            startQuickLaunchSession()
        } else {
            if forQuickLaunch {
                cancelQuickLaunch()
            }
            await continueStartupAfterWindowReveal()
        }
    }

    func signOut() {
        do {
            try credentialStore.clearCredential()
            if activeDownloadID != nil || isGooglePlayBusy {
                cancelActiveDownloadWork()
            }
            activeGameUpdateCheckID = nil
            hasVerifiedMinecraftAccess = false
            cancelUnusedRuntimeUpdate()
            credential = nil
            didTryLoadingStoredCredential = false
            credentialAccessDenied = false
            latestVersion = nil
            googlePlayLatestVersion = nil
            downloadState = DownloadState()
            clearMessages()
        } catch {
            show(error)
        }
    }

    func completeLogin(email: String, userID: String, oauthToken: String) async -> Bool {
        do {
            try Task.checkCancellation()
            hasVerifiedMinecraftAccess = false
            clearMessages()
            downloadState = DownloadState(phase: .authenticating)
            let savedCredential = try await googlePlayClient.auth(email: email, userID: userID, oauthToken: oauthToken)
            try Task.checkCancellation()
            try credentialStore.saveCredential(savedCredential)
            credential = savedCredential
            credentialAccessDenied = false
            didTryLoadingStoredCredential = true
            downloadState = DownloadState()
            errorText = nil
            await fetchLatest()
            if selectedVersion == nil,
               hasVerifiedMinecraftAccess,
               LauncherPreferences.automaticallyCheckRuntimeUpdates,
               !isRuntimeBusy {
                startAutomaticRuntimeUpdate()
            }
            return true
        } catch let error where error is CancellationError || Task.isCancelled {
            if downloadState.phase == .authenticating {
                downloadState = DownloadState()
            }
            return false
        } catch {
            downloadState = DownloadState(versionName: latestVersion?.versionName, phase: .failed, error: error.localizedDescription)
            show(error)
            return false
        }
    }

    func loadStoredCredentialIfNeeded() throws -> GoogleCredential? {
        if let credential {
            return credential
        }
        guard !didTryLoadingStoredCredential else {
            return nil
        }
        didTryLoadingStoredCredential = true
        let storedCredential = try credentialStore.loadCredential()
        credential = storedCredential
        return storedCredential
    }
}
