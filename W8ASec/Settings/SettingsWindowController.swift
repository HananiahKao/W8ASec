import AppKit
import SwiftUI

final class SettingsWindowController: NSObject {
    private var window: NSWindow?

    func show() {
        if window == nil {
            let settingsView = SettingsView()
            let hostingController = NSHostingController(rootView: settingsView)

            let window = NSWindow(contentViewController: hostingController)
            window.setFrame(NSRect(x: 100, y: 100, width: 500, height: 600), display: true)
            window.styleMask = [.titled, .closable, .resizable, .miniaturizable]
            window.title = "W8ASec Settings"
            window.level = .floating
            window.isMovable = true
            window.hasShadow = true
            window.minSize = NSSize(width: 400, height: 400)
            window.delegate = self

            self.window = window
        }

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        window?.close()
        window = nil
    }
}

extension SettingsWindowController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        window = nil
    }
}
