import MinecraftBedrockLauncherCore
import SwiftUI

struct VersionsSettingsView: View {
    @ObservedObject var model: LauncherViewModel
    @Environment(\.dismiss) private var dismiss

    @AppStorage(LauncherPreferences.allowUnsupportedMinecraftVersionsKey)
    private var allowUnsupportedMinecraftVersions = false

    @AppStorage(LauncherPreferences.automaticallyCheckRuntimeUpdatesKey)
    private var automaticallyCheckRuntimeUpdates = true

    @AppStorage(LauncherPreferences.automaticallyCheckGameUpdatesKey)
    private var automaticallyCheckGameUpdates = true

    @AppStorage(LauncherPreferences.automaticallyInstallGameUpdatesKey)
    private var automaticallyInstallGameUpdates = false

    @State private var pendingRuntimeVersion: String?
    @State private var versionPendingDeletion: InstalledVersion?
    @State private var installedVersionSizes: [Int: Int64] = [:]
    @State private var alertMessage: String?
    @State private var isPresentingUnsupportedVersionsWarning = false

    private static let latestTag = 0
    private static let pickerWidth: CGFloat = 110

    var body: some View {
        SettingsScrollPane {
            VStack(alignment: .leading, spacing: 18) {
                versionSections
            }
        }
        .dismissesOnEscape(dismiss)
        .task {
            await model.refreshMinecraftVersions()
            await model.refreshRuntimeReleases()
        }
        .task(id: model.installedVersions) {
            await measureInstalledVersions()
        }
        .alert(
            "Compatibility Risk",
            isPresented: isPresenting($pendingRuntimeVersion),
            presenting: pendingRuntimeVersion
        ) { version in
            Button("Cancel", role: .cancel) {}
            Button("Download Anyway", role: .destructive) {
                model.selectRuntimeVersion(version)
            }
        } message: { _ in
            Text("Older runtime versions may be incompatible with the installed Minecraft version.")
        }
        .confirmationDialog(
            "Delete Minecraft \(versionPendingDeletion?.versionName ?? "")?",
            isPresented: isPresenting($versionPendingDeletion),
            presenting: versionPendingDeletion
        ) { version in
            Button("Delete", role: .destructive) {
                Task { _ = await model.deleteInstalledVersion(version) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The game files of this version will be removed. Worlds and settings are kept.")
        }
        .alert("Allow unsupported versions?", isPresented: $isPresentingUnsupportedVersionsWarning) {
            Button("Allow Anyway", role: .destructive) {
                allowUnsupportedMinecraftVersions = true
                model.refreshSelectedVersionCompatibility()
                if model.credential != nil {
                    Task { await model.fetchLatest() }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Minecraft versions not listed by the current compatibility patch may fail to launch or crash.")
        }
        .alert("Could Not Switch Version", isPresented: isPresenting($alertMessage)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage ?? "")
        }
    }

    @ViewBuilder
    private var versionSections: some View {
        SettingsSection(title: "Minecraft") {
                SettingsRow(title: "Version", subtitle: minecraftSubtitle, systemImage: "cube") {
                    minecraftVersionPicker
                }
                if model.pinnedMinecraftVersion == nil {
                    Divider()
                    MenuPickerRow(
                        title: "Updates",
                        subtitle: automaticallyCheckRuntimeUpdates
                            ? "Keep Minecraft up to date"
                            : "Turn on runtime updates first",
                        systemImage: "arrow.triangle.2.circlepath",
                        selection: minecraftUpdateModeBinding,
                        options: [
                            .init(title: "Off", value: MinecraftUpdateMode.off.rawValue),
                            .init(title: "Check", value: MinecraftUpdateMode.onlyCheck.rawValue),
                            .init(title: "Install", value: MinecraftUpdateMode.checkAndInstall.rawValue)
                        ],
                        isDisabled: !automaticallyCheckRuntimeUpdates
                    )
                }
                Divider()
                ToggleRow(
                    title: "Unsupported Versions",
                    subtitle: "Allow unverified Minecraft versions",
                    systemImage: "exclamationmark.triangle",
                    isOn: unsupportedMinecraftVersionsBinding
                )
            }

            SettingsSection(title: "Runtime") {
                SettingsRow(title: "Version", subtitle: runtimeSubtitle, systemImage: "cpu") {
                    runtimeVersionPicker
                }
                if LauncherPreferences.runtimeVersion == nil {
                    Divider()
                    ToggleRow(
                        title: "Updates",
                        subtitle: "Keep native components up to date",
                        systemImage: "arrow.triangle.2.circlepath",
                        isOn: $automaticallyCheckRuntimeUpdates
                    )
                }
            }

            if !installedVersions.isEmpty {
                SettingsSection(title: "Installed") {
                    DividedForEach(items: installedVersions) { version in
                        DeleteRow(
                            title: "Minecraft \(version.versionName)",
                            subtitle: installedSubtitle(for: version),
                            systemImage: isInUse(version) ? "checkmark.circle" : "shippingbox",
                            isWorking: false,
                            isComplete: false,
                            isDisabled: model.isStorageActionBusy,
                            actionTitle: "Delete Minecraft \(version.versionName)",
                            action: { versionPendingDeletion = version }
                        )
                    }
                }
            }
    }

    private var installedVersions: [InstalledVersion] {
        model.installedVersions.sorted { $0.versionCode > $1.versionCode }
    }

    private var minecraftListings: [MinecraftVersionListing] {
        var listings = MinecraftVersionCatalog.listings(
            supported: model.supportedMinecraftVersions,
            releases: model.minecraftReleases,
            includesUnsupported: allowUnsupportedMinecraftVersions
        )
        if let pinned = model.pinnedMinecraftVersion, !listings.contains(where: { $0.versionCode == pinned.versionCode }) {
            listings.append(MinecraftVersionListing(
                versionName: pinned.versionName,
                versionCode: pinned.versionCode,
                isSupported: model.supportedMinecraftVersions.contains(pinned)
            ))
            listings.sort { $0.versionCode > $1.versionCode }
        }
        return listings
    }

    private var minecraftVersionPicker: some View {
        let listings = minecraftListings
        let verified = listings.filter(\.isSupported)
        let unverified = listings.filter { !$0.isSupported }
        return Picker("Minecraft Version", selection: minecraftSelection) {
            Text("Latest").tag(Self.latestTag)
            if !verified.isEmpty {
                Section("Verified") {
                    ForEach(verified) { listing in
                        Text(listing.versionName).tag(listing.versionCode)
                    }
                }
            }
            if !unverified.isEmpty {
                Section("Unverified") {
                    ForEach(unverified) { listing in
                        Text(listing.versionName).tag(listing.versionCode)
                    }
                }
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .frame(width: Self.pickerWidth, alignment: .trailing)
        .disabled(model.isGooglePlayBusy || model.isLaunchingGame || model.isDeletingGame || model.credentialAccessDenied)
    }

    private var minecraftSelection: Binding<Int> {
        Binding(
            get: { model.pinnedMinecraftVersion?.versionCode ?? Self.latestTag },
            set: { code in
                guard code != Self.latestTag else {
                    model.selectMinecraftVersion(nil)
                    return
                }
                guard let listing = minecraftListings.first(where: { $0.versionCode == code }) else {
                    return
                }
                requestMinecraftVersion(
                    SupportedMinecraftVersion(versionName: listing.versionName, versionCode: listing.versionCode)
                )
            }
        )
    }

    private func requestMinecraftVersion(_ version: SupportedMinecraftVersion) {
        let isInstalled = model.installedVersions.contains { $0.versionCode == version.versionCode }
        guard isInstalled || model.credential != nil else {
            alertMessage = "Sign in with Google Play to download Minecraft \(version.versionName)."
            return
        }
        model.selectMinecraftVersion(version)
    }

    private var minecraftSubtitle: String {
        if model.isBackingUpWorlds {
            return "Backing up worlds"
        }
        if model.isGooglePlayBusy, let versionName = model.downloadState.versionName {
            return "Installing \(versionName)"
        }
        if model.isLoadingMinecraftVersions {
            return "Loading versions"
        }
        if let selected = model.selectedVersion,
           selected.versionCode < LauncherPreferences.lastLaunchedMinecraftVersionCode {
            return "Backs up worlds before it starts"
        }
        return model.pinnedMinecraftVersion == nil
            ? "Newest supported"
            : "Stays on this version"
    }

    private func installedSubtitle(for version: InstalledVersion) -> String {
        var parts: [String] = []
        if let size = installedVersionSizes[version.versionCode] {
            parts.append(SettingsFormat.bytes(size))
        }
        if isInUse(version) {
            parts.append("In use")
        }
        return parts.isEmpty ? " " : parts.joined(separator: " · ")
    }

    private func isInUse(_ version: InstalledVersion) -> Bool {
        model.selectedVersion?.versionCode == version.versionCode
    }

    private func measureInstalledVersions() async {
        let versions = model.installedVersions
        let sizes = await Task.detached(priority: .utility) {
            Dictionary(
                versions.map { ($0.versionCode, directorySize(at: $0.installPath)) },
                uniquingKeysWith: { first, _ in first }
            )
        }.value
        installedVersionSizes = sizes
    }

    private var minecraftUpdateModeBinding: Binding<Int> {
        Binding(
            get: {
                guard automaticallyCheckGameUpdates else {
                    return MinecraftUpdateMode.off.rawValue
                }
                return automaticallyInstallGameUpdates
                    ? MinecraftUpdateMode.checkAndInstall.rawValue
                    : MinecraftUpdateMode.onlyCheck.rawValue
            },
            set: { rawValue in
                let mode = MinecraftUpdateMode(rawValue: rawValue) ?? .onlyCheck
                automaticallyCheckGameUpdates = mode != .off
                automaticallyInstallGameUpdates = mode == .checkAndInstall
            }
        )
    }

    private var unsupportedMinecraftVersionsBinding: Binding<Bool> {
        Binding(
            get: { allowUnsupportedMinecraftVersions },
            set: { isEnabled in
                if isEnabled {
                    isPresentingUnsupportedVersionsWarning = true
                } else {
                    allowUnsupportedMinecraftVersions = false
                    model.refreshSelectedVersionCompatibility()
                    Task { await model.prepareUnsupportedMinecraftVersionRollbackIfNeeded() }
                }
            }
        )
    }

    private var runtimeVersions: [String] {
        var versions = model.availableRuntimeReleases.map(\.version)
        if let pinned = LauncherPreferences.runtimeVersion, !versions.contains(pinned) {
            versions.insert(pinned, at: 0)
        }
        return versions
    }

    private var runtimeVersionPicker: some View {
        let versions = runtimeVersions
        return Picker("Runtime Version", selection: runtimeSelection(in: versions)) {
            Text("Latest").tag(Self.latestTag)
            if !versions.isEmpty {
                Divider()
                ForEach(Array(versions.enumerated()), id: \.element) { index, version in
                    Text(version).tag(index + 1)
                }
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .frame(width: Self.pickerWidth, alignment: .trailing)
        .disabled(model.isRuntimeBusy || model.isDeletingRuntime || model.isLaunchingGame)
    }

    private func runtimeSelection(in versions: [String]) -> Binding<Int> {
        Binding(
            get: {
                guard let pinned = LauncherPreferences.runtimeVersion,
                      let index = versions.firstIndex(of: pinned) else {
                    return Self.latestTag
                }
                return index + 1
            },
            set: { tag in
                guard tag != Self.latestTag else {
                    model.selectRuntimeVersion(nil)
                    return
                }
                let version = versions[tag - 1]
                if version != LauncherPreferences.runtimeVersion {
                    pendingRuntimeVersion = version
                }
            }
        )
    }

    private var runtimeSubtitle: String {
        switch model.runtimeState.phase {
        case .checking, .downloading, .installing:
            return model.runtimeState.detail ?? "Updating"
        case .failed:
            return model.runtimeState.error ?? "Runtime failed"
        case .missing:
            return "Not installed"
        case .ready:
            return model.runtimeState.version.map { "Installed: \($0)" } ?? "Installed"
        }
    }

}

private func directorySize(at url: URL) -> Int64 {
    guard let enumerator = FileManager.default.enumerator(
        at: url,
        includingPropertiesForKeys: [.isRegularFileKey, .totalFileAllocatedSizeKey]
    ) else {
        return 0
    }
    var total: Int64 = 0
    for case let fileURL as URL in enumerator {
        let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .totalFileAllocatedSizeKey])
        if values?.isRegularFile == true {
            total += Int64(values?.totalFileAllocatedSize ?? 0)
        }
    }
    return total
}

private enum MinecraftUpdateMode: Int {
    case off
    case onlyCheck
    case checkAndInstall
}
