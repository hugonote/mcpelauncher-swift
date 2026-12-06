import AppKit
import SwiftUI

struct LauncherTouchBarConfigurator: NSViewRepresentable {
    var configuration: LauncherTouchBarConfiguration

    func makeCoordinator() -> LauncherTouchBarCoordinator {
        LauncherTouchBarCoordinator(configuration: configuration)
    }

    func makeNSView(context: Context) -> WindowAccessorView {
        let view = WindowAccessorView()
        view.windowDidChange = { [weak coordinator = context.coordinator] window in
            coordinator?.attach(to: window)
        }
        context.coordinator.update(configuration)
        return view
    }

    func updateNSView(_ view: WindowAccessorView, context: Context) {
        view.windowDidChange = { [weak coordinator = context.coordinator] window in
            coordinator?.attach(to: window)
        }
        context.coordinator.update(configuration)
        context.coordinator.attach(to: view.window)
    }

    static func dismantleNSView(_ view: WindowAccessorView, coordinator: LauncherTouchBarCoordinator) {
        coordinator.detach(from: view.window)
        view.windowDidChange = nil
    }
}
