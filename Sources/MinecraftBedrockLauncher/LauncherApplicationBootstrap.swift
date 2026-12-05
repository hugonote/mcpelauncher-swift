import AppKit
import MinecraftBedrockLauncherCore
import SwiftUI

@MainActor
enum LauncherApplicationBootstrap {
    static func run() {
        if let game = NSRunningApplication.runningApplications(
            withBundleIdentifier: RuntimeLauncher.clientBundleIdentifier
        ).first {
            runWithoutWindow { urls in
                if !urls.isEmpty {
                    presentStartupAlert(
                        title: "Could Not Import Minecraft Content",
                        message: "Minecraft is running. Quit Minecraft, then open the file again."
                    )
                }
                game.activate()
            }
            return
        }

        let instanceCoordinator = LauncherInstanceCoordinator()

        switch instanceCoordinator.role {
        case .primary:
            LauncherPrimaryInstanceContext.coordinator = instanceCoordinator
            MinecraftBedrockLauncherApp.main()
        case .secondary:
            runWithoutWindow { urls in
                if !(await instanceCoordinator.forward(urls)) {
                    presentStartupAlert(
                        title: urls.isEmpty
                            ? "Could Not Activate Minecraft Bedrock Launcher"
                            : "Could Not Send Minecraft Content to the Running Launcher",
                        message: "The running launcher did not acknowledge the request. Quit it and try again."
                    )
                }
            }
        case .failed(let message):
            presentStartupAlert(title: "Could Not Start Minecraft Bedrock Launcher", message: message)
        }
    }

    private static func runWithoutWindow(handlingOpenRequest handler: @escaping @MainActor ([URL]) async -> Void) {
        let application = NSApplication.shared
        let delegate = OpenRequestApplicationDelegate(handler: handler)
        application.delegate = delegate
        application.setActivationPolicy(.prohibited)
        application.run()
        withExtendedLifetime(delegate) {}
    }

    private static func presentStartupAlert(title: String, message: String) {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        application.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}

@MainActor
private final class OpenRequestApplicationDelegate: NSObject, NSApplicationDelegate {
    private let handler: @MainActor ([URL]) async -> Void
    private var activationFallbackTask: Task<Void, Never>?
    private var receivedOpenURLs = false

    init(handler: @escaping @MainActor ([URL]) async -> Void) {
        self.handler = handler
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        scheduleActivationFallback()
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        handle(urls)
    }

    private func handle(_ urls: [URL]) {
        receivedOpenURLs = receivedOpenURLs || !urls.isEmpty
        activationFallbackTask?.cancel()
        Task { @MainActor [weak self] in
            guard let self else {
                return
            }
            await handler(urls)
            NSApp.terminate(nil)
        }
    }

    private func scheduleActivationFallback() {
        activationFallbackTask?.cancel()
        activationFallbackTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let self, !Task.isCancelled, !receivedOpenURLs else {
                return
            }
            activationFallbackTask = nil
            handle([])
        }
    }
}
