import AppKit

/// Shared lifecycle mechanics for a full-screen, shielding-level overlay window.
///
/// The caller constructs its own `NSWindow` subclass (sized to the target screen) and
/// assigns its content view; this controller applies the overlay window configuration,
/// presents it (hiding menu bar, Dock and cursor), keeps it sized to the main screen,
/// and handles fade-out / immediate teardown.
final class FullScreenOverlayWindowController: NSObject {
    private var window: NSWindow?
    private var screenChangeObserver: NSObjectProtocol?

    var isShowing: Bool { window != nil }

    func show(window win: NSWindow) {
        guard window == nil else { return }

        win.isOpaque = true
        win.backgroundColor = .black
        win.hasShadow = false
        win.isMovable = false
        win.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) - 1)
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        win.acceptsMouseMovedEvents = true
        win.alphaValue = 1.0

        win.isReleasedWhenClosed = false

        NSApp.presentationOptions = [.hideMenuBar, .hideDock]
        NSCursor.hide()

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        win.makeFirstResponder(win.contentView)

        screenChangeObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleScreenChange()
        }

        self.window = win
    }

    func dismiss(completion: (() -> Void)?) {
        guard let win = window else { return }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.3
            win.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            guard let self else { return }
            self.finalizeExit()
            completion?()
        })
    }

    func forceDismiss() {
        guard window != nil else { return }
        finalizeExit()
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
