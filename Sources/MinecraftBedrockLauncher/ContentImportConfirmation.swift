import Foundation
import MinecraftBedrockLauncherCore
import Observation
import SwiftUI

@MainActor
@Observable
final class ContentImportConfirmation {
    private(set) var warnings: [ContentPackCompatibilityWarning] = []
    private var continuation: CheckedContinuation<Bool, Never>?
    private var requestID: UUID?

    var isPresented: Bool { continuation != nil }

    var message: String {
        let summary = warnings.count == 1
            ? "This content requires a newer Minecraft version and may not appear in Minecraft."
            : "These content items require a newer Minecraft version and may not appear in Minecraft."
        if warnings.count == 1, let warning = warnings.first {
            return [summary, "", LauncherViewModel.compatibilityWarningSentence(for: warning)].joined(separator: "\n")
        }
        let remainingItem = warnings.count - 5 == 1 ? "item" : "items"
        let warningLines = LauncherViewModel.compatibilityWarningLines(
            warnings,
            remainingText: "more incompatible content \(remainingItem)."
        )
        return ([summary, ""] + warningLines).joined(separator: "\n")
    }

    func confirm(_ warnings: [ContentPackCompatibilityWarning]) async -> Bool {
        let requestID = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(returning: false)
                    return
                }
                precondition(self.continuation == nil)
                self.warnings = warnings
                self.requestID = requestID
                self.continuation = continuation
            }
        } onCancel: {
            Task { @MainActor in
                if self.requestID == requestID {
                    self.resolve(false)
                }
            }
        }
    }

    func resolve(_ shouldImport: Bool) {
        let pending = continuation
        continuation = nil
        requestID = nil
        warnings = []
        pending?.resume(returning: shouldImport)
    }
}

extension View {
    func contentImportConfirmationAlert(_ confirmation: ContentImportConfirmation) -> some View {
        alert(
            confirmation.warnings.count == 1
                ? "Minecraft content may be incompatible."
                : "Some Minecraft content may be incompatible.",
            isPresented: Binding(
                get: { confirmation.isPresented },
                set: { if !$0 { confirmation.resolve(false) } }
            )
        ) {
            Button("Skip", role: .cancel) {
                confirmation.resolve(false)
            }
            Button("Import Anyway", role: .destructive) {
                confirmation.resolve(true)
            }
        } message: {
            Text(confirmation.message)
        }
    }
}
