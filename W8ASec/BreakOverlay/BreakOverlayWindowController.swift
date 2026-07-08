import AppKit
import SwiftUI

final class BreakOverlayWindowController: NSObject {
    private var window: BreakOverlayWindow?
    private var screenChangeObserver: NSObjectProtocol?
    private var keyboardHandler: KeyboardHandler?

    func show() {
        guard window == nil, let screen = NSScreen.main else { return }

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
        win.keyboardDelegate = keyboardHandler

        win.isReleasedWhenClosed = false

        NSApp.presentationOptions = [.hideMenuBar, .hideDock]
        NSCursor.hide()

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        win.makeFirstResponder(hosting)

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

    func forceDismiss() {
        guard window != nil else { return }
        finalizeExit()
    }

    private func finalizeExit() {
        window?.orderOut(nil)
        window = nil
        keyboardHandler = nil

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
