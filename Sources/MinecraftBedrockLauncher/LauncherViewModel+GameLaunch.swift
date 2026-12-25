import AppKit
import Foundation
import MinecraftBedrockLauncherCore

extension LauncherViewModel {
    func worldBackupPolicy(
        for version: InstalledVersion,
        lastLaunchedVersionCode: Int = LauncherPreferences.lastLaunchedMinecraftVersionCode
    ) -> LaunchWorldBackup {
        if lastLaunchedVersionCode == 0, FileManager.default.fileExists(atPath: paths.minecraftWorldsURL.path) {
            return .all
        }
        return LaunchWorldBackup(
            versionCode: version.versionCode,
            lastLaunchedVersionCode: lastLaunchedVersionCode,
            automatic: LauncherPreferences.automaticallyBackUpWorlds
        )
    }

    func playSelected(captureLog: Bool = false) async {
        guard validateLauncherBundle(), !isGameLaunchBlocked else {
            return
        }
        do {
            isBlockingNetworkUnavailable = false
            clearMessages()
            guard let selectedVersion else {
                return
            }
            guard registry.isInstalled(selectedVersion) else {
                installedVersions = (try? registry.load()) ?? []
                try? registry.save(installedVersions)
                self.selectedVersion = nil
                let downloadTask = startDownloadAndInstallLatest()
                let installed = await withTaskCancellationHandler {
                    await downloadTask.value
                } onCancel: {
                    downloadTask.cancel()
                }
                if installed, !Task.isCancelled {
                    await playSelected(captureLog: captureLog)
                } else {
                    try? reloadInstalledVersions()
                }
                return
            }
            isLaunchingGame = true
            guard let runtimePath = await ensureRuntimeForUse() else {
                isLaunchingGame = false
                return
            }
            let patchPath = try await compatibilityPatchPath(for: selectedVersion)
            let launcher = RuntimeLauncher()
            let credentialsHelperDirectory = credentialsHelperURL().deletingLastPathComponent()
            let googleCredential = try loadStoredCredentialIfNeeded()
            let logURL = captureLog ? logURL(named: "launch-\(selectedVersion.versionName)") : nil
            let dataPath = paths.minecraftDataURL
            try applyRuntimeClientPreferences(dataPath: dataPath)
            let backupPolicy = worldBackupPolicy(for: selectedVersion)
            if backupPolicy != .none {
                try await backUpWorldsBeforeLaunch(of: selectedVersion, policy: backupPolicy)
            }
            let modDirectories = ModManager(paths: paths)
                .enabledModDirectories(minecraftVersionName: selectedVersion.versionName)
            if shouldWarmUpFirstLaunch(dataPath: dataPath) {
                try await prepareFirstLaunchUntilReady(
                    launcher: launcher,
                    runtimePath: runtimePath,
                    version: selectedVersion,
                    patchPath: patchPath,
                    dataPath: dataPath,
                    credentialsHelperDirectory: credentialsHelperDirectory,
                    googleCredential: googleCredential,
                    captureLog: captureLog
                )
            }
            let clientWrapperExecutableURL = clientWrapperExecutableURL()
            let clientWrapperIconURL = clientWrapperIconURL()
            try await runOffMain {
                try launcher.launchDetached(
                    runtimePath: runtimePath,
                    version: selectedVersion,
                    compatibilityPatchPath: patchPath,
                    modDirectories: modDirectories,
                    dataPath: dataPath,
                    credentialsHelperDirectory: credentialsHelperDirectory,
                    googleCredential: googleCredential,
                    logURL: logURL,
                    clientWrapperExecutableURL: clientWrapperExecutableURL,
                    clientWrapperIconURL: clientWrapperIconURL
                )
            }
            LauncherPreferences.lastLaunchedMinecraftVersionCode = selectedVersion.versionCode
            NSApplication.shared.setActivationPolicy(.accessory)
            NSApplication.shared.terminate(nil)
        } catch {
            isLaunchingGame = false
            downloadState = DownloadState(versionName: selectedVersion?.versionName, phase: .failed, error: error.localizedDescription)
            show(error)
        }
    }

    private func backUpWorldsBeforeLaunch(of version: InstalledVersion, policy: LaunchWorldBackup) async throws {
        let previousState = downloadState
        downloadState = DownloadState(
            versionName: version.versionName,
            progress: 0.98,
            phase: .preparingFirstLaunch,
            detail: "Backing up worlds"
        )
        isBackingUpWorlds = true
        defer { isBackingUpWorlds = false }
        let manager = WorldBackupManager(paths: paths)
        _ = try await runOffMain {
            try manager.backUpBeforeLaunch(policy)
        }
        downloadState = previousState
    }

    func prepareFirstLaunchUntilReady(
        launcher: RuntimeLauncher,
        runtimePath: URL,
        version: InstalledVersion,
        patchPath: URL,
        dataPath: URL,
        credentialsHelperDirectory: URL,
        googleCredential: GoogleCredential?,
        captureLog: Bool
    ) async throws {
        var lastWarmUpLogURL: URL?
        for attempt in 1...3 {
            downloadState = DownloadState(
                versionName: version.versionName,
                progress: 0.98,
                phase: .preparingFirstLaunch,
                detail: "Preparing first launch"
            )

            let warmUpLogURL = captureLog
                ? logURL(named: "first-launch-warmup-\(version.versionName)", suffix: "-attempt-\(attempt)")
                : nil
            lastWarmUpLogURL = warmUpLogURL
            let result = try await runOffMain {
                try launcher.warmUpFirstLaunch(
                    runtimePath: runtimePath,
                    version: version,
                    compatibilityPatchPath: patchPath,
                    dataPath: dataPath,
                    credentialsHelperDirectory: credentialsHelperDirectory,
                    googleCredential: googleCredential,
                    logURL: warmUpLogURL
                )
            }
            if result == .loadedPairIP {
                return
            }
        }

        throw LauncherError.gameLaunchFailed(
            status: 11,
            logURL: lastWarmUpLogURL,
            outputTail: "First launch preparation did not create pass.token."
        )
    }

    private func shouldWarmUpFirstLaunch(dataPath: URL) -> Bool {
        !firstLaunchTokenURLs(dataPath: dataPath).contains {
            FileManager.default.fileExists(atPath: $0.path)
        }
    }

    func invalidateFirstLaunchTokens(dataPath: URL) {
        for url in firstLaunchTokenURLs(dataPath: dataPath) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    func firstLaunchTokenURLs(dataPath: URL) -> [URL] {
        [
            firstLaunchTokenURL(dataPath: dataPath),
            dataPath.appendingPathComponent("mcpelauncher-updates-oss.pass", isDirectory: false)
        ]
    }

    func firstLaunchTokenURL(dataPath: URL) -> URL {
        dataPath.appendingPathComponent("pass.token", isDirectory: false)
    }

    private func bundledHelperURL(named name: String) -> URL {
        return Bundle.main.bundleURL
            .appendingPathComponent("Contents", isDirectory: true)
            .appendingPathComponent("Helpers", isDirectory: true)
            .appendingPathComponent(name, isDirectory: false)
    }

    func credentialsHelperURL() -> URL {
        return bundledHelperURL(named: "mcpelauncher-ui-qt")
    }

    private func clientWrapperExecutableURL() -> URL? {
        return bundledHelperURL(named: "mcpelauncher-client-wrapper")
    }

    private func clientWrapperIconURL() -> URL? {
        let iconFile = Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") as? String
        let iconName = iconFile?.replacingOccurrences(of: ".icns", with: "") ?? "minecraft-bedrock"
        return Bundle.main.url(forResource: iconName, withExtension: "icns")
    }

    private func logURL(named name: String, suffix: String = "") -> URL {
        let stamp = ISO8601DateFormatter()
            .string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
        return paths.logsURL.appendingPathComponent("\(name)-\(stamp)\(suffix).log", isDirectory: false)
    }
}
