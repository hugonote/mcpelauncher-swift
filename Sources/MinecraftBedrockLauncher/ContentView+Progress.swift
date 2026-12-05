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

    private func progressBar<Accessory: View>(
        value: Double? = nil,
        primary: String,
        secondary: String? = nil,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) -> some View {
        VStack(spacing: 6) {
            ProgressView(value: value)
            HStack(spacing: 8) {
                progressText(primary: primary, secondary: secondary)
                accessory()
            }
        }
    }

    private func progressText(primary: String, secondary: String?) -> some View {
        VStack(spacing: 1) {
            progressLine(primary, font: .caption, style: .secondary)
                .frame(maxWidth: .infinity)

            progressLine(secondary ?? " ", font: .caption2, style: .tertiary)
                .frame(maxWidth: .infinity)
        }
        .frame(height: 31)
    }

    private func progressLine(_ text: String, font: Font, style: HierarchicalShapeStyle) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(style)
            .lineLimit(1)
            .truncationMode(.middle)
            .monospacedDigit()
    }

    var isShowingProgress: Bool {
        if model.canSkipRuntimeUpdateCheck {
            return true
        }
        if isShowingDownloadProgress {
            return true
        }
        if isProcessingQueuedContentImport {
            return true
        }
        if hasQueuedOrActiveContentImport {
            return true
        }
        if model.isImportingContent {
            return true
        }
        if model.isCheckingLauncherUpdates {
            return true
        }
        return model.isRuntimeBusy
    }

    private var isShowingDownloadProgress: Bool {
        model.downloadState.phase != .idle
            && model.downloadState.phase != .failed
            && model.downloadState.phase != .installed
    }

    private var isDeterminateDownloadProgress: Bool {
        model.downloadState.phase == .downloading || model.downloadState.phase == .extracting
    }

    private var isDeterminateRuntimeProgress: Bool {
        model.runtimeState.phase == .downloading && model.runtimeState.progress > 0
    }

    private var runtimeStatusText: String {
        switch model.runtimeState.phase {
        case .missing:
            return "Not installed"
        case .checking:
            return model.runtimeState.detail ?? "Checking"
        case .downloading:
            return model.runtimeState.detail ?? "Downloading"
        case .installing:
            return model.runtimeState.detail ?? "Installing"
        case .ready:
            let version = model.runtimeState.version ?? "Installed"
            if let detail = model.runtimeState.detail, !detail.isEmpty {
                return "\(version) - \(detail)"
            }
            return version
        case .failed:
            return model.runtimeState.error ?? "Runtime update failed"
        }
    }

    private var runtimeProgressText: String {
        let state = model.runtimeState
        if state.phase == .downloading {
            var parts: [String] = []
            if let bytes = state.bytesReceived, let total = state.totalBytes, total > 0 {
                let percent = Double(bytes) / Double(total) * 100
                parts.append(String(format: "%.1f%%", percent))
                parts.append("\(Self.byteFormatter.string(fromByteCount: bytes)) / \(Self.byteFormatter.string(fromByteCount: total))")
            }
            if !parts.isEmpty {
                return parts.joined(separator: " - ")
            }
        }
        return state.detail ?? runtimeStatusText
    }

    private var runtimeSecondaryProgressText: String? {
        guard model.runtimeState.phase == .downloading else {
            return nil
        }
        return speedAndETA(speed: model.runtimeState.speedBytesPerSecond, eta: model.runtimeState.etaSeconds)
    }

    private var downloadStatusText: String {
        let state = model.downloadState
        if state.phase == .downloading {
            var parts: [String] = []
            if let bytes = state.bytesReceived, let total = state.totalBytes, total > 0 {
                let percent = Double(bytes) / Double(total) * 100
                parts.append(String(format: "%.1f%%", percent))
                parts.append("\(Self.byteFormatter.string(fromByteCount: bytes)) / \(Self.byteFormatter.string(fromByteCount: total))")
            }
            if parts.isEmpty {
                parts.append("Downloading")
            }
            return parts.joined(separator: " - ")
        }
        if let detail = state.detail {
            return detail
        }
        switch state.phase {
        case .idle:
            return "Ready"
        case .authenticating:
            return "Signing in"
        case .fetchingLatest:
            return "Checking for updates"
        case .downloading:
            return "Downloading"
        case .extracting:
            return "Extracting"
        case .preparingFirstLaunch:
            return "Preparing first launch"
        case .installed:
            return "Installed"
        case .failed:
            return state.error ?? "Failed"
        }
    }

    private var downloadSecondaryStatusText: String? {
        guard model.downloadState.phase == .downloading else {
            return nil
        }
        return speedAndETA(speed: model.downloadState.speedBytesPerSecond, eta: model.downloadState.etaSeconds)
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
