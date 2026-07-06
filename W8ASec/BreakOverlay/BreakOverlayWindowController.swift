import AppKit
import SwiftUI

class BreakOverlayWindowController: NSObject {
    private var window: NSWindow?

    func show() {
        guard let screen = NSScreen.main else { return }

        if window == nil {
            let overlayView = BreakOverlayView(onDismiss: { [weak self] in
                self?.dismiss()
            })

            let hostingController = NSHostingController(rootView: overlayView)
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false, screen: screen)
            window.contentViewController = hostingController
            window.styleMask = .borderless
            window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) - 1)
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.isOpaque = true
            window.backgroundColor = .black
            window.hasShadow = false
            window.isMovable = false

            self.window = window
        }

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        NSApp.presentationOptions = [.hideMenuBar, .hideDock]
        NSCursor.hide()
    }

    func dismiss() {
        NSCursor.unhide()
        NSApp.presentationOptions = []

        guard let window = window else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            window.animator().alphaValue = 0
        } completionHandler: {
            window.orderOut(nil)
        }
    }
}
