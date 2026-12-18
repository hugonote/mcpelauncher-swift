import Foundation
import MinecraftBedrockLauncherCore

extension LauncherViewModel {
    func deleteRuntime() async -> Bool {
        stopRuntimeUpdateWork()
        do {
            isDeletingRuntime = true
            defer { isDeletingRuntime = false }
            let runtimeURL = paths.runtimeURL
            try await runOffMain {
                try FileManager.default.replaceDirectory(at: runtimeURL)
            }
            runtimeState = RuntimeState(phase: .missing, detail: "Runtime is not installed.")
            clearMessages()
            return true
        } catch {
            show(error)
            return false
        }
    }

    private func stopRuntimeUpdateWork() {
        activeRuntimeUpdateID = nil
        runtimeUpdateTask?.cancel()
        runtimeUpdateTask = nil
        lastRuntimeProgressUpdate = nil
        stopRuntimeSkipDelay()
    }

    private func stopRuntimeSkipDelay() {
        runtimeSkipDelayTask?.cancel()
        runtimeSkipDelayTask = nil
        canSkipRuntimeUpdateCheck = false
    }

    func startRuntimeInstall() {
        runtimeUpdateTask?.cancel()
        runtimeUpdateTask = Task { [weak self] in
            _ = await self?.ensureRuntimeForUse()
        }
    }

    func startAutomaticRuntimeUpdate() {
        runtimeUpdateTask?.cancel()
        runtimeUpdateTask = Task { [weak self] in
            await self?.updateRuntimeIfNeeded()
        }
    }

    func refreshRuntimeReleases() async {
        guard !didLoadRuntimeReleases, !isLoadingRuntimeReleases else {
            return
        }
        isLoadingRuntimeReleases = true
        defer { isLoadingRuntimeReleases = false }
        let manager = runtimeManager
        guard let releases = try? await manager.availableReleases() else {
            return
        }
        availableRuntimeReleases = releases
        didLoadRuntimeReleases = true
    }

    func selectRuntimeVersion(_ version: String?) {
        guard version != LauncherPreferences.runtimeVersion else {
            return
        }
        LauncherPreferences.runtimeVersion = version
        startAutomaticRuntimeUpdate()
    }

    func cancelRuntimeDownload() {
        guard runtimeState.phase == .downloading else {
            return
        }
        stopRuntimeUpdateWork()

        runtimeState = installedRuntimeState(detail: "Using installed runtime; runtime download canceled.")
        clearMessages()
    }

    func skipRuntimeUpdateCheck() {
        guard canSkipRuntimeUpdateCheck else {
            return
        }
        stopRuntimeUpdateWork()
        if credential != nil && LauncherPreferences.canAutomaticallyCheckGameUpdates {
            shouldSkipNextAutomaticGameUpdateCheck = true
        }
        skipActiveGameUpdateCheckForRuntimeSkip()

        useInstalledRuntimeAfterSkippedUpdate()
    }

    func refreshInstalledRuntimeState() {
        runtimeState = installedRuntimeState(detail: "Using installed runtime.")
    }

    private func installedRuntimeState(detail: String) -> RuntimeState {
        let manager = runtimeManager
        guard manager.hasInstalledRuntime(version: LauncherPreferences.runtimeVersion) else {
            return RuntimeState(phase: .missing, detail: "Runtime is not installed.")
        }
        return RuntimeState(phase: .ready, version: manager.installedMetadata()?.version ?? "Installed", detail: detail)
    }

    private func useInstalledRuntimeAfterSkippedUpdate() {
        let state = installedRuntimeState(detail: "Using installed runtime; update skipped.")
        if state.phase == .ready {
            errorText = nil
        }
        runtimeState = state
    }

    private func updateRuntimeIfNeeded() async {
        refreshInstalledRuntimeState()
        let hasRuntime = runtimeState.phase == .ready

        await installRuntime(
            forceStatus: hasRuntime ? "Checking for updates" : "Downloading runtime",
            phase: hasRuntime ? .checking : .downloading,
            allowsSkip: hasRuntime
        )
    }

    func ensureRuntimeForUse() async -> URL? {
        if let ready = runtimePathForReadyRuntime() {
            return ready
        }
        await installRuntime(forceStatus: "Downloading runtime", phase: .downloading)
        return runtimePathForReadyRuntime()
    }

    private func installRuntime(
        forceStatus: String,
        phase: RuntimePhase,
        allowsSkip: Bool = false
    ) async {
        guard canDownloadRuntime else {
            return
        }
        let manager = runtimeManager
        let updateID = UUID()
        activeRuntimeUpdateID = updateID
        stopRuntimeSkipDelay()
        lastRuntimeProgressUpdate = nil
        errorState = LauncherErrorState()
        updateWarningText = nil
        runtimeState = RuntimeState(phase: phase, version: runtimeState.version, detail: forceStatus)
        if allowsSkip {
            runtimeSkipDelayTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard !Task.isCancelled else {
                    return
                }
                guard self?.activeRuntimeUpdateID == updateID,
                      self?.runtimeState.phase == .checking else {
                    return
                }
                self?.canSkipRuntimeUpdateCheck = true
            }
        }
        do {
            let release = if let version = LauncherPreferences.runtimeVersion {
                try await manager.resolveRelease(version: version)
            } else {
                try await manager.resolveLatestRelease()
            }
            try Task.checkCancellation()
            if allowsSkip {
                canSkipRuntimeUpdateCheck = false
            }
            let metadata = try await manager.install(release, progress: runtimeDownloadProgress(for: updateID))
            guard activeRuntimeUpdateID == updateID, !Task.isCancelled else {
                return
            }
            refreshSelectedVersionCompatibility()
            stopRuntimeSkipDelay()
            activeRuntimeUpdateID = nil
            updateWarningText = nil
            runtimeState = RuntimeState(phase: .ready, version: metadata.version, detail: metadata.assetName)
        } catch is CancellationError {
            guard activeRuntimeUpdateID == updateID else {
                return
            }
            stopRuntimeSkipDelay()
            activeRuntimeUpdateID = nil
            useInstalledRuntimeAfterSkippedUpdate()
        } catch {
            guard activeRuntimeUpdateID == updateID else {
                return
            }
            stopRuntimeSkipDelay()
            activeRuntimeUpdateID = nil
            let state = installedRuntimeState(
                detail: "Using installed runtime; update check failed: \(error.localizedDescription)"
            )
            if state.phase == .ready {
                refreshSelectedVersionCompatibility()
                errorText = nil
                updateWarningText = "Runtime update check failed"
                runtimeState = state
                return
            }
            runtimeState = RuntimeState(phase: .failed, error: error.localizedDescription)
            show(error)
        }
    }

    private func runtimeDownloadProgress(for updateID: UUID) -> @Sendable (DownloadProgress) -> Void {
        { [weak self] progress in
            Task { @MainActor in
                self?.updateRuntimeDownloadProgress(progress, updateID: updateID)
            }
        }
    }

    func updateRuntimeDownloadProgress(_ progress: DownloadProgress, updateID: UUID) {
        guard activeRuntimeUpdateID == updateID else { return }
        guard shouldPublishProgress(
            bytesReceived: progress.bytesReceived,
            totalBytes: progress.totalBytes,
            lastUpdate: &lastRuntimeProgressUpdate
        ) else {
            return
        }
        stopRuntimeSkipDelay()
        let fraction = progress.fractionCompleted
        let progressValue = fraction > 0 ? min(max(fraction, 0.02), 1) : runtimeState.progress
        let isComplete = progress.totalBytes.map { $0 > 0 && progress.bytesReceived >= $0 } ?? false
        if isComplete {
            runtimeState = RuntimeState(
                phase: .installing,
                version: runtimeState.version,
                detail: "Installing runtime",
                progress: 1,
                transfer: progress
            )
            return
        }
        runtimeState = RuntimeState(
            phase: .downloading,
            version: runtimeState.version,
            detail: runtimeDownloadStatusText(for: progress),
            progress: progressValue,
            transfer: progress
        )
    }

    private func runtimeDownloadStatusText(for progress: DownloadProgress) -> String {
        guard let total = progress.totalBytes, total > 0 else {
            return "Downloading runtime"
        }
        let percent = Double(progress.bytesReceived) / Double(total) * 100
        return String(format: "Downloading runtime %.1f%%", percent)
    }

    func runtimePathForReadyRuntime() -> URL? {
        let manager = runtimeManager
        guard manager.hasInstalledRuntime(version: LauncherPreferences.runtimeVersion) else {
            return nil
        }
        if runtimeState.phase != .ready {
            refreshInstalledRuntimeState()
        }
        return paths.runtimeURL
    }

    func ensureRuntimeReadyForGameWork() async -> Bool {
        if runtimePathForReadyRuntime() != nil {
            return true
        }
        if !isRuntimeBusy {
            startRuntimeInstall()
        }
        await runtimeUpdateTask?.value
        return runtimePathForReadyRuntime() != nil
    }

    func cancelUnusedRuntimeUpdate() {
        guard selectedVersion == nil,
              runtimeState.phase != .installing else {
            return
        }
        stopRuntimeUpdateWork()
        refreshInstalledRuntimeState()
    }
}
