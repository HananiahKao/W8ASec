import AppKit
import SwiftUI

/// Non-forced "Edit Today's Plan" window hosting `DailyPlannerView` in ordinary window chrome
/// (titled, resizable, closable) — unlike `DailyPlanOverlayWindowController`, this is never
/// full-screen or shielding and can be opened/closed by the user at any time. Same shape as
/// `SettingsWindowController`.
final class DailyPlanWindowController: NSObject {
    private var window: NSWindow?
    private var draft: DailyPlanDraft?
    private let planManager: DailyPlanManager
    private let calendarProviderFactory: CalendarProviderFactory
    private let onClosed: (() -> Void)?

    init(
        planManager: DailyPlanManager,
        calendarProviderFactory: CalendarProviderFactory,
        onClosed: (() -> Void)? = nil
    ) {
        self.planManager = planManager
        self.calendarProviderFactory = calendarProviderFactory
        self.onClosed = onClosed
    }

    func show(asChildOf parent: NSWindow? = nil) {
        if window == nil {
            let draft = DailyPlanDraft(seedFrom: planManager)
            self.draft = draft
            let plannerView = DailyPlannerView(
                draft: draft,
                calendarProviderFactory: calendarProviderFactory,
                onCommit: { [weak self] in
                    guard let self else { return }
                    self.draft?.commit(into: self.planManager)
                    self.window?.close()
                }
            )
            let hostingController = NSHostingController(rootView: plannerView)

            let window = NSWindow(contentViewController: hostingController)
            window.setFrame(NSRect(x: 100, y: 100, width: 700, height: 600), display: true)
            window.styleMask = [.titled, .closable, .resizable, .miniaturizable]
            window.title = "Edit Today's Plan"
            window.isMovable = true
            window.hasShadow = true
            window.minSize = NSSize(width: 600, height: 400)
            window.delegate = self

            self.window = window
        }

        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)

        if let parent {
            parent.addChildWindow(window!, ordered: .above)
        }
    }

    func close() {
        window?.close()
        window = nil
    }
}

extension DailyPlanWindowController: NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard let draft, draft.hasChanges else { return true }
        let alert = NSAlert()
        alert.messageText = "Do you want to save the changes you made?"
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Don't Save")
        alert.addButton(withTitle: "Cancel")
        // This controller can be parented as a child window of a shielding overlay
        // (see DailyPlanOverlayWindowController / FullScreenOverlayWindowController), whose
        // level sits far above NSWindow's ordinary levels. An alert at the default level would
        // render behind such a parent — invisible — while runModal() still blocks the main
        // thread and suppresses app-modal key equivalents (including Cmd+Q). Raise the alert's
        // own window to the shielding level unconditionally so it is always visible above
        // whatever this controller is parented to, with no effect when there is no parent.
        alert.window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        switch alert.runModal() {
        case .alertFirstButtonReturn: draft.commit(into: planManager); return true
        case .alertSecondButtonReturn: return true
        default: return false
        }
    }

    func windowWillClose(_ notification: Notification) {
        window?.parent?.removeChildWindow(window!)
        draft = nil
        onClosed?()
        window = nil
    }
}
