import AppKit
import SwiftUI

/// Non-forced "Edit Today's Plan" window hosting `DailyPlannerView` in ordinary window chrome
/// (titled, resizable, closable) — unlike `DailyPlanOverlayWindowController`, this is never
/// full-screen or shielding and can be opened/closed by the user at any time. Same shape as
/// `SettingsWindowController`.
final class DailyPlanWindowController: NSObject {
    private var window: NSWindow?
    private let planManager: DailyPlanManager
    private let calendarProviderFactory: CalendarProviderFactory

    init(planManager: DailyPlanManager, calendarProviderFactory: CalendarProviderFactory) {
        self.planManager = planManager
        self.calendarProviderFactory = calendarProviderFactory
    }

    func show() {
        if window == nil {
            let draft = DailyPlanDraft(seedFrom: planManager)
            let plannerView = DailyPlannerView(
                draft: draft,
                calendarProviderFactory: calendarProviderFactory,
                onCommit: { draft.commit(into: self.planManager) }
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
    }

    func close() {
        window?.close()
        window = nil
    }
}

extension DailyPlanWindowController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        window = nil
    }
}
