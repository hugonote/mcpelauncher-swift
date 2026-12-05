import Foundation
import MinecraftBedrockLauncherCore

extension LauncherViewModel {
    func reloadInstalledVersions() throws {
        installedVersions = try registry.load()
        let preferred = preferredInstalledVersion()
        if selectedVersion != preferred {
            selectedVersion = preferred
        }
    }

    func preferredInstalledVersion() -> InstalledVersion? {
        let newest = installedVersions.max { $0.versionCode < $1.versionCode }
        guard let pinned = pinnedMinecraftVersion else {
            return newest
        }
        return installedVersions.first { $0.versionCode == pinned.versionCode } ?? newest
    }

    func refreshMinecraftVersions() async {
        refreshSelectedVersionCompatibility()
        guard minecraftReleases.isEmpty, !isLoadingMinecraftVersions else {
            return
        }
        isLoadingMinecraftVersions = true
        defer { isLoadingMinecraftVersions = false }
        if let metadata = try? await ensureCompatibilityPatch() {
            updateSupportedMinecraftVersions(from: metadata)
        }
        if let releases = try? await MinecraftVersionCatalog().fetchReleases() {
            minecraftReleases = releases
        }
    }

    func setPinnedMinecraftVersion(_ version: SupportedMinecraftVersion?) {
        LauncherPreferences.pinnedMinecraftVersion = version
        pinnedMinecraftVersion = version
    }

    func selectMinecraftVersion(_ version: SupportedMinecraftVersion?) {
        guard !isGooglePlayBusy, !isLaunchingGame, version != pinnedMinecraftVersion else {
            return
        }
        setPinnedMinecraftVersion(version)
        clearMessages()

        guard let version else {
            latestVersion = nil
            downloadState = DownloadState()
            if let newest = preferredInstalledVersion() {
                useInstalledVersion(newest, regeneratesFirstLaunchToken: true)
            }
            if credential != nil {
                Task { await fetchLatest() }
            }
            return
        }

        latestVersion = version
        if let installed = installedVersions.first(where: { $0.versionCode == version.versionCode }) {
            useInstalledVersion(installed, regeneratesFirstLaunchToken: true)
            downloadState = DownloadState(versionName: version.versionName)
        } else {
            startDownloadAndInstallLatest()
        }
    }

    func useInstalledVersion(_ version: InstalledVersion, regeneratesFirstLaunchToken: Bool) {
        if regeneratesFirstLaunchToken, selectedVersion?.versionCode != version.versionCode {
            try? FileManager.default.removeItem(at: firstLaunchTokenURL(dataPath: paths.minecraftDataURL))
        }
        selectedVersion = version
    }

    func deleteInstalledVersion(_ version: InstalledVersion) async -> Bool {
        guard !isStorageActionBusy else {
            return false
        }
        do {
            isDeletingGame = true
            defer { isDeletingGame = false }
            let registry = registry
            try await runOffMain {
                try registry.remove(version)
            }
            if pinnedMinecraftVersion?.versionCode == version.versionCode {
                setPinnedMinecraftVersion(nil)
                latestVersion = nil
            }
            installedVersions = try registry.load()
            if selectedVersion?.versionCode == version.versionCode {
                if let next = preferredInstalledVersion() {
                    useInstalledVersion(next, regeneratesFirstLaunchToken: true)
                } else {
                    selectedVersion = nil
                    downloadState = DownloadState()
                }
            }
            if latestVersion == nil, credential != nil {
                Task { await fetchLatest() }
            }
            return true
        } catch {
            show(error)
            return false
        }
    }
}
