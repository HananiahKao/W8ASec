import AppKit

/// Shared lifecycle mechanics for a full-screen, shielding-level overlay window.
///
/// The caller constructs its own `NSWindow` subclass (sized to the target screen) and
/// assigns its content view; this controller applies the overlay window configuration,
/// presents it (hiding menu bar and Dock, and the cursor unless `hidesCursor` is false — interactive
/// content needs it visible), keeps it sized to the main screen, and handles fade-out / immediate
/// teardown.
final class FullScreenOverlayWindowController: NSObject {
    private var window: NSWindow?
    private var screenChangeObserver: NSObjectProtocol?
    /// Whether THIS instance called `NSCursor.hide()` for the current window, so `finalizeExit()`
    /// unhides exactly once per hide and stays balanced independently of other instances.
    private var didHideCursor = false

    var isShowing: Bool { window != nil }

    /// The window currently being shown (or `nil`), so a caller can parent another window to it
    /// (e.g. the gap-filler's "Open Planner" child window) without this controller exposing its
    /// own window type.
    var currentWindow: NSWindow? { window }

    func show(window win: NSWindow, hidesCursor: Bool = true) {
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
        if hidesCursor {
            NSCursor.hide()
            didHideCursor = true
        }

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
        let windowBeingDismissed = win

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.3
            win.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            guard let self else { return }
            // A newer dismiss, a `forceDismiss()`, or a new `show(window:)` may have already torn
            // this window down (and possibly presented a different one) during the fade. Only the
            // completion belonging to the still-current window may finalize, so an overlapping
            // dismiss can't order out a window it wasn't started for.
            guard self.window === windowBeingDismissed else { return }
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

        if didHideCursor {
            NSCursor.unhide()
            didHideCursor = false
        }
        NSApp.presentationOptions = []
    }

    private func handleScreenChange() {
        guard let win = window, let screen = NSScreen.main else { return }
        win.setFrame(screen.frame, display: true, animate: false)
    }
}
