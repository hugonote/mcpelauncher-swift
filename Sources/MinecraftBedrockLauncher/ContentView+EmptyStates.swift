import SwiftUI

extension ContentView {
    func retryCredentialAccess() {
        Task {
            let wasQuickLaunch = pendingQuickLaunch && !hasQueuedOrActiveContentImport
            pendingQuickLaunch = false
            await model.retryStoredCredentialAccess(forQuickLaunch: wasQuickLaunch)
        }
    }

    var keychainErrorView: some View {
        VStack(spacing: 12) {
            DrawOnSymbolView(systemName: "key.slash", size: 36)
                .accessibilityHidden(true)

            emptyStateText(
                "Keychain Access Needed",
                "Authorization lets the launcher check Google Play and download Minecraft"
            )

            emptyStateButton("Retry", systemImage: "arrow.clockwise", action: retryCredentialAccess)
                .keyboardShortcut(.defaultAction)
        }
        .offset(y: -18)
    }

    var corruptedAppView: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 38))
                .foregroundStyle(.yellow)
                .primaryIconBounce()
                .accessibilityHidden(true)

            emptyStateText("Application Corrupted", "Reinstall the launcher and try again.", lineLimit: 2)

            emptyStateButton("Close", systemImage: "xmark") {
                window?.close()
            }
        }
        .offset(y: -18)
    }

    var networkUnavailableView: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                DrawOnSymbolView(systemName: "network.slash", size: 54)
                    .frame(width: 68, height: 68)
                    .accessibilityHidden(true)

                emptyStateText("No Internet Connection", networkUnavailableMessage, maxWidth: 276)
            }

            emptyStateButton("Retry", systemImage: "arrow.clockwise") {
                Task { await model.retryBlockingNetworkUnavailableIfNeeded() }
            }
            .keyboardShortcut(.defaultAction)
            .frame(height: 32)
        }
        .offset(y: -26)
    }

    private func emptyStateText(
        _ title: String,
        _ message: String,
        lineLimit: Int = 3,
        maxWidth: CGFloat = 260
    ) -> some View {
        VStack(spacing: 5) {
            Text(title)
                .font(.title3.weight(.semibold))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(lineLimit)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: maxWidth)
        }
    }

    private func emptyStateButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.body.weight(.semibold))
                .frame(width: 96)
        }
        .launcherProminentButtonStyle()
        .controlSize(.large)
    }

    private var networkUnavailableMessage: String {
        if model.selectedVersion == nil {
            return "Connect to download Minecraft"
        }
        return "Connect to download the runtime"
    }
}
