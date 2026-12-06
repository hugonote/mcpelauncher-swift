import Foundation
import MinecraftBedrockLauncherCore

extension LauncherViewModel {
    func show(_ error: Error) {
        writeLastErrorLog(error)
        let issue = LauncherIssue(error: error)
        errorState = LauncherErrorState(
            activeIssue: issue,
            errorText: error.localizedDescription,
            isBlockingNetworkUnavailable: shouldShowBlockingNetworkUnavailable(for: issue)
        )
    }

    func clearMessages() {
        errorText = nil
        updateWarningText = nil
    }

    func writeLastErrorLog(_ error: Error) {
        let stamp = ISO8601DateFormatter().string(from: Date())
        var toolOutput = ""
        if case LauncherError.contentPackImportFailed(_, _, let output) = error {
            toolOutput = output
        }
        let content = """
        \(stamp)
        \(type(of: error))
        \(error.localizedDescription)
        \(toolOutput)
        """
        do {
            try FileManager.default.createDirectory(at: paths.logsURL, withIntermediateDirectories: true)
            try Data(content.utf8).write(
                to: paths.logsURL.appendingPathComponent("last-error.log", isDirectory: false),
                options: [.atomic]
            )
        } catch {
        }
    }

    private func shouldShowBlockingNetworkUnavailable(for issue: LauncherIssue) -> Bool {
        guard selectedVersion == nil || !isRuntimeReady else {
            return false
        }
        return issue == .networkUnavailable
    }
}
