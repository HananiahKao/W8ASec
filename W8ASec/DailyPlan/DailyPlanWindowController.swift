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
    /// Shared with the `DailyPlannerView`/`TimeGridView` this controller hosts, so
    /// `windowShouldClose(_:)` can force any open popover's pending edit into `draft.plan`
    /// before checking `hasChanges` — see `PopoverEditFlusher`'s doc comment.
    private let editFlusher = PopoverEditFlusher()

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
                    guard let self, let draft = self.draft else { return }
                    if draft.commit(into: self.planManager) {
                        self.window?.close()
                    } else {
                        // The live plan rolled over to a different day while this window was
                        // open (e.g. left open across midnight) — committing would write a
                        // stale day's blocks into today's plan, so it was refused. Keep the
                        // window open rather than closing and silently discarding the user's
                        // edits; tell them why so they're not stuck wondering why Commit did
                        // nothing.
                        self.showStaleDayAlert()
                    }
                },
                editFlusher: editFlusher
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
        // Fold any still-open popover's live edits into `draft.plan` before reading
        // `hasChanges` below — its own dismiss callback isn't guaranteed to have run first.
        editFlusher.flush()

        guard let draft, draft.hasChanges else { return true }

        // A sheet is already up (e.g. this close arrived again while the user hadn't yet
        // answered the first one — shouldn't normally happen since AppKit only calls this once
        // per close attempt, but guards against stacking a second sheet if it ever does).
        guard sender.attachedSheet == nil else { return false }

        let alert = NSAlert()
        alert.messageText = "Do you want to save the changes you made?"
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Don't Save")
        alert.addButton(withTitle: "Cancel")
        // This controller can be parented as a child window of a shielding overlay (see
        // DailyPlanOverlayWindowController / FullScreenOverlayWindowController), whose level
        // sits far above NSWindow's ordinary levels. `runModal()` was tried here previously —
        // raising `alert.window.level` beforehand — but an isolated probe proved `runModal()`
        // resets the alert's own window level back down once its modal session starts,
        // regardless of what was set beforehand, so the alert still rendered behind the
        // shielding overlay while also blocking the main thread and suppressing Cmd+Q (an
        // app-modal session's key-equivalent suppression covers the whole app, not just this
        // window). `beginSheetModal(for:)` avoids both problems: a sheet attaches to and
        // inherits its parent window's level/ordering (confirmed by the same probe, extended to
        // the sheet path), and never runs an app-modal session, so nothing it does can ever
        // suppress Cmd+Q.
        alert.beginSheetModal(for: sender) { [weak self] response in
            guard let self, let draft = self.draft else { return }
            switch response {
            case .alertFirstButtonReturn:
                if draft.commit(into: self.planManager) {
                    // `close()`, not `performClose(_:)` — the user already made their choice;
                    // `performClose` would re-run `windowShouldClose` and show the alert again.
                    sender.close()
                } else {
                    self.showStaleDayAlert()
                }
            case .alertSecondButtonReturn:
                sender.close()
            default:
                break
            }
        }
        return false
    }

    /// Shown instead of closing when `commit(into:)` refuses a stale-day draft (the live plan
    /// rolled over to a new day while this window was open). Never silently discards the user's
    /// edits — but also gives them a one-click way out ("Discard Changes") rather than forcing
    /// them back through the Save/Don't Save sheet (where Save would just fail again the same
    /// way, since the draft is still seeded for the old day): "Discard Changes" closes the
    /// window outright; "Keep Editing" leaves it open with the stale draft, in case they want to
    /// copy anything out before reopening the planner fresh for today.
    private func showStaleDayAlert() {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = "This plan is for a day that's already passed"
        alert.informativeText = "Today's plan has already moved on, so these edits can no longer be saved. Discard them and close, or keep editing to copy anything out first."
        alert.addButton(withTitle: "Discard Changes")
        alert.addButton(withTitle: "Keep Editing")
        alert.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn else { return }
            self.window?.close()
        }
    }

    func windowWillClose(_ notification: Notification) {
        window?.parent?.removeChildWindow(window!)
        draft = nil
        onClosed?()
        window = nil
    }
}
