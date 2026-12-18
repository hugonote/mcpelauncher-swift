import Foundation
import SwiftUI

extension ContentView {
    @ViewBuilder
    var progress: some View {
        if model.isImportingContent {
            progressBar(
                value: model.contentImportProgress?.fraction,
                primary: model.importingContentDescription?.importingText ?? "Importing Minecraft content",
                secondary: model.contentImportProgress?.text
            )
        } else if isProcessingQueuedContentImport {
            progressBar(primary: "Importing Minecraft content")
        } else if hasQueuedOrActiveContentImport {
            progressBar(primary: "Preparing Minecraft content import")
        } else if model.canSkipRuntimeUpdateCheck {
            runtimeProgress
        } else if model.isGooglePlayBusy {
            let isDownloading = model.downloadState.phase == .downloading
            progressBar(
                value: isDownloading ? model.downloadState.progress : nil,
                primary: downloadStatusText,
                secondary: downloadSecondaryStatusText
            ) {
                if isDownloading {
                    BorderlessButton("Cancel Download", systemImage: "xmark") {
                        model.cancelDownload()
                    }
                    .controlSize(.small)
                }
            }
        } else if model.isRuntimeBusy {
            runtimeProgress
        } else if model.isCheckingLauncherUpdates {
            progressBar(primary: "Checking for updates")
        }
    }

    private var runtimeProgress: some View {
        let phase = model.runtimeState.phase
        let canSkip = model.canSkipRuntimeUpdateCheck
        return progressBar(
            value: isDeterminateRuntimeProgress ? model.runtimeState.progress : nil,
            primary: runtimeProgressText,
            secondary: runtimeSecondaryProgressText
        ) {
            if phase == .downloading, !canSkip {
                BorderlessButton("Cancel Runtime Download", systemImage: "xmark") {
                    model.cancelRuntimeDownload()
                }
                .controlSize(.small)
            }
        }
        .padding(.bottom, canSkip ? 20 : 0)
        .overlay(alignment: .bottom) {
            if phase == .checking || canSkip {
                BorderlessButton(
                    title: "Skip Runtime and Google Play Update Checks",
                    action: { model.skipRuntimeUpdateCheck() }
                ) {
                    Label("Skip", systemImage: "forward.end")
                        .labelStyle(.titleAndIcon)
                }
                .controlSize(.small)
                .disabled(!canSkip)
                .opacity(canSkip ? 1 : 0)
                .accessibilityHidden(!canSkip)
            }
        }
    }

    @ViewBuilder
    private func progressBar<Accessory: View>(
        value: Double? = nil,
        primary: String,
        secondary: String? = nil,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) -> some View {
        if let value {
            VStack(spacing: 6) {
                ProgressView(value: value)
                HStack(spacing: 8) {
                    progressText(primary: primary, secondary: secondary)
                    accessory()
                }
            }
        } else {
            HStack(spacing: 8) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .controlSize(.small)
                VStack(alignment: .leading, spacing: 1) {
                    progressLine(primary, font: .caption)
                    if let secondary {
                        progressLine(secondary, font: .caption2)
                    }
                }
                accessory()
            }
            .frame(height: 31)
            .frame(maxWidth: .infinity)
        }
    }

    private func progressText(primary: String, secondary: String?) -> some View {
        VStack(spacing: 1) {
            progressLine(primary, font: .caption)
                .frame(maxWidth: .infinity)

            progressLine(secondary ?? " ", font: .caption2)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(secondary == nil)
        }
        .frame(height: 31)
    }

    private func progressLine(_ text: String, font: Font) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .monospacedDigit()
    }

    var isShowingProgress: Bool {
        if model.canSkipRuntimeUpdateCheck {
            return true
        }
        if model.isGooglePlayBusy {
            return true
        }
        if hasQueuedOrActiveContentImport {
            return true
        }
        if model.isCheckingLauncherUpdates {
            return true
        }
        return model.isRuntimeBusy
    }

    private var isDeterminateRuntimeProgress: Bool {
        model.runtimeState.phase == .downloading && model.runtimeState.progress > 0
    }

    private var runtimeProgressText: String {
        let state = model.runtimeState
        if state.phase == .downloading,
           let text = byteProgressText(bytes: state.transfer?.bytesReceived, total: state.transfer?.totalBytes) {
            return text
        }
        return state.detail ?? ""
    }

    private var runtimeSecondaryProgressText: String? {
        guard model.runtimeState.phase == .downloading else {
            return nil
        }
        return speedAndETA(speed: model.runtimeState.transfer?.speedBytesPerSecond, eta: model.runtimeState.transfer?.etaSeconds)
    }

    private var downloadStatusText: String {
        let state = model.downloadState
        if state.phase == .downloading {
            return byteProgressText(bytes: state.transfer?.bytesReceived, total: state.transfer?.totalBytes) ?? "Downloading"
        }
        if let detail = state.detail {
            return detail
        }
        switch state.phase {
        case .authenticating:
            return "Signing in"
        case .fetchingLatest:
            return "Checking for updates"
        case .extracting:
            return "Extracting"
        case .preparingFirstLaunch:
            return "Preparing first launch"
        case .downloading, .idle, .installed, .failed:
            return ""
        }
    }

    private var downloadSecondaryStatusText: String? {
        guard model.downloadState.phase == .downloading else {
            return nil
        }
        return speedAndETA(speed: model.downloadState.transfer?.speedBytesPerSecond, eta: model.downloadState.transfer?.etaSeconds)
    }

    private func byteProgressText(bytes: Int64?, total: Int64?) -> String? {
        guard let bytes, let total, total > 0 else {
            return nil
        }
        let percent = String(format: "%.1f%%", Double(bytes) / Double(total) * 100)
        return "\(percent) - \(Self.byteFormatter.string(fromByteCount: bytes)) / \(Self.byteFormatter.string(fromByteCount: total))"
    }

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter
    }()

    nonisolated static func formatETA(_ seconds: Double) -> String {
        let value = max(Int(seconds.rounded()), 0)
        if value >= 3600 {
            return "\(value / 3600)h \((value % 3600) / 60)m"
        }
        if value >= 60 {
            return "\(value / 60)m \(value % 60)s"
        }
        return "\(value)s"
    }

    private func speedAndETA(speed: Double?, eta: Double?) -> String? {
        var parts: [String] = []
        if let speed, speed > 1 {
            parts.append("\(Self.byteFormatter.string(fromByteCount: Int64(speed)))/s")
        }
        if let eta, eta.isFinite, eta > 0 {
            parts.append("\(Self.formatETA(eta)) left")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " - ")
    }
}
