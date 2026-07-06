import AppKit
import SwiftUI

final class BreakOverlayWindowController: NSObject {
    private var window: BreakOverlayWindow?
    private var screenChangeObserver: NSObjectProtocol?

    func show() {
        guard window == nil, let screen = NSScreen.main else { return }

        let overlayView = BreakOverlayView(onDismiss: { [weak self] in
            self?.dismiss()
        })

        let hosting = NSHostingView(rootView: overlayView)
        hosting.autoresizingMask = [.width, .height]

        let win = BreakOverlayWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        win.isOpaque = true
        win.backgroundColor = .black
        win.hasShadow = false
        win.isMovable = false
        win.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) - 1)
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        win.acceptsMouseMovedEvents = true
        win.alphaValue = 1.0

        hosting.frame = screen.frame
        win.contentView = hosting

        win.isReleasedWhenClosed = false

        NSApp.presentationOptions = [.hideMenuBar, .hideDock]
        NSCursor.hide()

        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        screenChangeObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleScreenChange()
        }

        self.window = win
    }

    func dismiss() {
        guard let win = window else { return }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.3
            win.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            self?.finalizeExit()
        })
    }

    private func finalizeExit() {
        window?.orderOut(nil)
        window = nil

        if let observer = screenChangeObserver {
            NotificationCenter.default.removeObserver(observer)
            screenChangeObserver = nil
        }

        NSCursor.unhide()
        NSApp.presentationOptions = []
    }

    private func handleScreenChange() {
        guard let win = window, let screen = NSScreen.main else { return }
        win.setFrame(screen.frame, display: true, animate: false)
    }
}

private final class BreakOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override var acceptsFirstResponder: Bool { true }
}
