import AppKit
import SwiftUI

final class BreakOverlayWindowController: NSObject {
    private let overlay = FullScreenOverlayWindowController()
    private var keyboardHandler: KeyboardHandler?

    var isShowing: Bool { overlay.isShowing }

    func show() {
        guard !overlay.isShowing, let screen = NSScreen.main else { return }

        keyboardHandler = KeyboardHandler()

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

        hosting.frame = screen.frame
        win.contentView = hosting
        win.keyboardDelegate = keyboardHandler

        overlay.show(window: win)
    }

    func dismiss() {
        overlay.dismiss(completion: { [weak self] in
            self?.keyboardHandler = nil
        })
    }

    func forceDismiss() {
        guard overlay.isShowing else { return }
        overlay.forceDismiss()
        keyboardHandler = nil
    }
}

private final class KeyboardHandler {
    private var spaceHoldStartTime: Date?
    private var holdProgressTimer: Timer?
}

private final class BreakOverlayWindow: NSWindow {
    weak var keyboardDelegate: KeyboardHandler?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.characters == " " {
            NSApp.windows.first { $0 is BreakOverlayWindow }?.contentView?.notifySpaceDown()
        }
        super.keyDown(with: event)
    }

    override func keyUp(with event: NSEvent) {
        if event.characters == " " {
            NSApp.windows.first { $0 is BreakOverlayWindow }?.contentView?.notifySpaceUp()
        }
        super.keyUp(with: event)
    }
}

extension NSView {
    func notifySpaceDown() {
        if self is NSHostingView<BreakOverlayView> {
            NotificationCenter.default.post(name: NSNotification.Name("BreakOverlaySpaceDown"), object: nil)
        }
    }

    func notifySpaceUp() {
        if self is NSHostingView<BreakOverlayView> {
            NotificationCenter.default.post(name: NSNotification.Name("BreakOverlaySpaceUp"), object: nil)
        }
    }
}
