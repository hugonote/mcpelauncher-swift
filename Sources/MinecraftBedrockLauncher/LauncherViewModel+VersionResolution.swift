import Foundation
import MinecraftBedrockLauncherCore

struct MinecraftVersionResolution {
    var reportedLatest: SupportedMinecraftVersion
    var downloadable: SupportedMinecraftVersion
    var googlePlayLatestVersion: SupportedMinecraftVersion?
    var newestSupportedVersion: SupportedMinecraftVersion?
    var usedSupportedFallback: Bool
}

struct DownloadableVersionResolution {
    var downloadable: SupportedMinecraftVersion
    var newestSupportedVersion: SupportedMinecraftVersion?
}

extension LauncherViewModel {
    func fetchLatest() async {
        let verifiesMinecraftAccess = selectedVersion == nil
        if verifiesMinecraftAccess {
            hasVerifiedMinecraftAccess = false
        }
        let checkID = beginGameUpdateCheck()
        defer {
            if activeGameUpdateCheckID == checkID, downloadState.phase == .fetchingLatest {
                downloadState = idleDownloadState
            }
            finishGameUpdateCheck(checkID)
        }
        do {
            isBlockingNetworkUnavailable = false
            clearMessages()
            guard let credential = try loadStoredCredentialIfNeeded() else {
                throw LauncherError.missingCredential
            }
            guard isActiveGameUpdateCheck(checkID) else {
                return
            }
            downloadState = DownloadState(phase: .fetchingLatest)
            let resolution = try await resolveDownloadableVersion(credential: credential)
            guard isActiveGameUpdateCheck(checkID) else {
                return
            }
            if verifiesMinecraftAccess {
                hasVerifiedMinecraftAccess = true
            }
            applyVersionResolution(resolution)
            let latest = resolution.reportedLatest
            let downloadable = resolution.downloadable
            latestVersion = downloadable
            downloadState = DownloadState(versionName: downloadable.versionName)
            errorText = nil
            if selectedVersion?.versionCode == downloadable.versionCode
                || downloadable.versionCode != latest.versionCode {
                refreshSelectedVersionCompatibility()
            }
        } catch {
            guard isActiveGameUpdateCheck(checkID) else {
                return
            }
            if selectedVersion != nil {
                downloadState = DownloadState()
                updateWarningText = "Update check failed"
            } else {
                downloadState = DownloadState(phase: .failed, error: error.localizedDescription)
                show(error)
            }
        }
    }

    func refreshVersionInfo() async {
        let checkedGameBeforeRuntime = selectedVersion == nil && credential != nil
        if checkedGameBeforeRuntime {
            await fetchLatest()
        }
        if !isRuntimeBusy {
            startAutomaticRuntimeUpdate()
        }
        let updateTask = runtimeUpdateTask
        await updateTask?.value
        guard credential != nil, !checkedGameBeforeRuntime else {
            return
        }
        await fetchLatest()
    }

    private func beginGameUpdateCheck() -> UUID {
        let checkID = UUID()
        activeGameUpdateCheckID = checkID
        return checkID
    }

    private func finishGameUpdateCheck(_ checkID: UUID) {
        if activeGameUpdateCheckID == checkID {
            activeGameUpdateCheckID = nil
        }
    }

    private func isActiveGameUpdateCheck(_ checkID: UUID) -> Bool {
        activeGameUpdateCheckID == checkID && !Task.isCancelled
    }

    func shouldRunAutomaticGameUpdateCheck() -> Bool {
        guard shouldSkipNextAutomaticGameUpdateCheck else {
            return true
        }
        shouldSkipNextAutomaticGameUpdateCheck = false
        return false
    }

    func skipActiveGameUpdateCheckForRuntimeSkip() {
        guard activeGameUpdateCheckID != nil else {
            return
        }
        activeGameUpdateCheckID = nil
        if downloadState.phase == .fetchingLatest {
            downloadState = idleDownloadState
        }
    }

    func applyVersionResolution(_ resolution: MinecraftVersionResolution) {
        googlePlayLatestVersion = resolution.googlePlayLatestVersion
        newestSupportedVersion = resolution.newestSupportedVersion
        if resolution.usedSupportedFallback {
            updateWarningText = "Latest Google Play version unavailable"
        }
    }

    func resolveDownloadableVersion(credential: GoogleCredential) async throws -> MinecraftVersionResolution {
        let latest: SupportedMinecraftVersion
        let usedSupportedFallback: Bool
        do {
            latest = try await googlePlayClient.latest(credential: credential)
            usedSupportedFallback = false
        } catch {
            latest = try await supportedVersionFallback(after: error)
            usedSupportedFallback = true
        }
        if selectedVersion == nil {
            try await googlePlayClient.checkDownloadAccess(versionCode: latest.versionCode, credential: credential)
        }
        let downloadableResolution = try await downloadableVersionResolution(for: latest)
        return MinecraftVersionResolution(
            reportedLatest: latest,
            downloadable: downloadableResolution.downloadable,
            googlePlayLatestVersion: usedSupportedFallback ? nil : latest,
            newestSupportedVersion: downloadableResolution.newestSupportedVersion,
            usedSupportedFallback: usedSupportedFallback
        )
    }

    private func supportedVersionFallback(after error: Error) async throws -> SupportedMinecraftVersion {
        guard canUseSupportedVersionFallback(after: error) else {
            throw error
        }
        let release = try await compatibilityPatchManager.resolveLatestPatch()
        guard let supported = release.supportedVersions.max(by: { $0.versionCode < $1.versionCode }) else {
            throw error
        }
        return supported
    }

    private func canUseSupportedVersionFallback(after error: Error) -> Bool {
        if case LauncherError.googlePlayRetrievalFailed = error {
            return true
        }
        return false
    }

    func downloadableVersion(for latest: SupportedMinecraftVersion) async throws -> SupportedMinecraftVersion {
        let resolution = try await downloadableVersionResolution(for: latest)
        newestSupportedVersion = resolution.newestSupportedVersion
        return resolution.downloadable
    }

    private func downloadableVersionResolution(for latest: SupportedMinecraftVersion) async throws -> DownloadableVersionResolution {
        let metadata = try await ensureCompatibilityPatch()
        updateSupportedMinecraftVersions(from: metadata)
        if let pinned = pinnedMinecraftVersion,
           metadata.supports(versionCode: pinned.versionCode)
            || LauncherPreferences.allowsUnsupportedMinecraftVersions {
            return DownloadableVersionResolution(
                downloadable: pinned,
                newestSupportedVersion: metadata.newestSupportedVersion
            )
        }
        if metadata.supports(versionCode: latest.versionCode)
            || LauncherPreferences.allowsUnsupportedMinecraftVersions {
            return DownloadableVersionResolution(
                downloadable: latest,
                newestSupportedVersion: metadata.newestSupportedVersion
            )
        }
        guard let supported = metadata.newestSupportedVersion else {
            throw LauncherError.unsupportedMinecraftVersion(
                versionName: latest.versionName,
                versionCode: latest.versionCode,
                supportedVersionName: nil,
                supportedVersionCode: nil
            )
        }
        return DownloadableVersionResolution(
            downloadable: supported,
            newestSupportedVersion: metadata.newestSupportedVersion
        )
    }

    func refreshSelectedVersionCompatibility() {
        let manager = compatibilityPatchManager
        let metadata = manager.installedMetadata()
        if let metadata {
            updateSupportedMinecraftVersions(from: metadata)
        }
        guard let selectedVersion, let metadata else {
            isSelectedVersionUnsupported = false
            return
        }
        newestSupportedVersion = metadata.newestSupportedVersion
        if LauncherPreferences.allowsUnsupportedMinecraftVersions {
            isSelectedVersionUnsupported = false
            return
        }
        isSelectedVersionUnsupported = !metadata.supports(versionCode: selectedVersion.versionCode)
    }

    func updateSupportedMinecraftVersions(from metadata: CompatibilityPatchMetadata) {
        if supportedMinecraftVersions != metadata.supportedVersions {
            supportedMinecraftVersions = metadata.supportedVersions
        }
    }

    func ensureCompatibilityPatch() async throws -> CompatibilityPatchMetadata {
        let manager = compatibilityPatchManager
        return try await Task.detached(priority: .utility) {
            try await manager.installLatest()
        }.value
    }

    func compatibilityPatchPath(for version: InstalledVersion) async throws -> URL {
        let manager = compatibilityPatchManager
        let allowsUnsupported = LauncherPreferences.allowsUnsupportedMinecraftVersions
        if let patchPath = manager.installedPatchPath(
            for: version.versionCode,
            allowsUnsupported: allowsUnsupported
        ) {
            return patchPath
        }
        let metadata = try await ensureCompatibilityPatch()
        if (metadata.supports(versionCode: version.versionCode) || allowsUnsupported),
           let patchPath = manager.installedPatchPath(
               for: version.versionCode,
               allowsUnsupported: allowsUnsupported
           ) {
            return patchPath
        }
        let supported = metadata.newestSupportedVersion
        throw LauncherError.unsupportedMinecraftVersion(
            versionName: version.versionName,
            versionCode: version.versionCode,
            supportedVersionName: supported?.versionName,
            supportedVersionCode: supported?.versionCode
        )
    }

    func prepareUnsupportedMinecraftVersionRollbackIfNeeded() async {
        do {
            let metadata = try await ensureCompatibilityPatch()
            newestSupportedVersion = metadata.newestSupportedVersion
            if let pinned = pinnedMinecraftVersion, !metadata.supports(versionCode: pinned.versionCode) {
                setPinnedMinecraftVersion(nil)
            }
            refreshSelectedVersionCompatibility()
            guard let selectedVersion,
                  let supported = metadata.newestSupportedVersion,
                  !metadata.supports(versionCode: selectedVersion.versionCode) else {
                return
            }
            latestVersion = supported
        } catch {
            show(error)
        }
    }
}
