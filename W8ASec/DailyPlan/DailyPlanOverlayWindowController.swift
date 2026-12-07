import AppKit
import SwiftUI

/// Presents the full-screen daily-plan overlay matching `DailyPlanScheduler.Status`: the real
/// `DailyPlannerView` for `.unplannedDay`, `GapFillerOverlayView` for `.gap`, and
/// `BlockDetailOverlayView` for `.blocking`. `.freeTime` has no overlay — the caller (Task 13)
/// is expected to call `dismiss()` directly rather than `show(for: .freeTime)`, though `show(for:)`
/// treats it the same way defensively.
///
/// Holds a single `FullScreenOverlayWindowController` and never swaps content in place: a new
/// `show(for:)` while already showing fades the current window out first, then presents the new
/// one from the fade's completion (matching `FullScreenOverlayWindowController.show(window:)`,
/// which no-ops while its window is still non-nil).
final class DailyPlanOverlayWindowController: NSObject {
    private let overlay = FullScreenOverlayWindowController()
    private let planManager: DailyPlanManager
    private let calendarProviderFactory: CalendarProviderFactory

    /// Set while a dismiss-then-present transition is in flight, so a `show(for:)` that arrives
    /// mid-fade replaces the queued content rather than racing a second animation.
    private var pendingStatus: DailyPlanScheduler.Status?

    /// The "Open Planner" window opened from the gap-filler, as a child of the overlay window.
    /// Fresh per gap presentation — never reused across a different parent.
    private var gapPlannerController: DailyPlanWindowController?

    /// Explicit `UndoManager` for the `.unplannedDay` case, which hosts `DailyPlannerView` directly
    /// inside this borderless overlay window rather than an ordinary `NSWindow`, and so may not
    /// vend a default undo manager via the responder chain. `EnvironmentValues.undoManager` is
    /// get-only in this SDK (SwiftUI reads it from the hosting window itself), so this is handed
    /// to the window via `DailyPlanOverlayWindow.explicitUndoManager` rather than `.environment(...)`.
    /// Torn down (via `removeAllActions()`) whenever a new status replaces this presentation,
    /// since the manager self-retains through any unconsumed registered action in its closures.
    private var unplannedDayUndoManager: UndoManager?

    init(planManager: DailyPlanManager, calendarProviderFactory: CalendarProviderFactory) {
        self.planManager = planManager
        self.calendarProviderFactory = calendarProviderFactory
    }

    func show(for status: DailyPlanScheduler.Status) {
        if status == .freeTime {
            dismiss()
            return
        }

        guard overlay.isShowing else {
            presentWindow(for: status)
            return
        }

        pendingStatus = status
        overlay.dismiss { [weak self] in
            guard let self, let next = self.pendingStatus else { return }
            self.pendingStatus = nil
            self.presentWindow(for: next)
        }
    }

    func dismiss() {
        pendingStatus = nil
        closeGapPlannerIfOpen()
        overlay.dismiss(completion: nil)
    }

    /// Immediate, unanimated teardown (sleep/wake), cancelling any queued transition. Any fade
    /// already in flight finds its window gone and no-ops.
    func forceDismiss() {
        pendingStatus = nil
        closeGapPlannerIfOpen()
        overlay.forceDismiss()
    }

    /// Closes the "Open Planner" child window and drops the reference, if one is open. Called
    /// whenever the overlay this window is parented to is about to be replaced or torn down —
    /// without this, the child window was left ordered out alongside its now-gone parent with no
    /// way back, with no delegate reachable to confirm anything. `DailyPlanWindowController.close()`
    /// closes unconditionally (it does not route through `windowShouldClose`, same as
    /// `NSWindow.close()`), so any unsaved edits in that draft are discarded here rather than
    /// confirmed — matching this fix's scope (no orphaned/invisible window, not a full teardown
    /// redesign with its own confirmation flow for a transition the user didn't directly cause).
    private func closeGapPlannerIfOpen() {
        gapPlannerController?.close()
        gapPlannerController = nil
    }

    private func presentWindow(for status: DailyPlanScheduler.Status) {
        guard let screen = NSScreen.main else { return }

        closeGapPlannerIfOpen()

        // The old presentation (if any) is being replaced — release its explicit undo manager
        // now rather than waiting on ARC, since it self-retains via any unconsumed action.
        unplannedDayUndoManager?.removeAllActions()
        unplannedDayUndoManager = nil
        if status == .unplannedDay {
            unplannedDayUndoManager = UndoManager()
        }

        // A raw NSHostingView assigned directly to `contentView`, not NSHostingController, is
        // deliberate: an earlier version of this comment claimed (wrongly) that this was the
        // cause of reminder drag-and-drop not working in this window. It wasn't — isolated
        // probing (varying one property at a time against a real test window) traced the actual
        // cause to this window's level being above 500 (`CGWindowLevelForKey(.draggingWindow)`),
        // which is where AppKit's own drag-session machinery lives; any window above that level
        // never receives draggingEntered/draggingUpdated, regardless of how its content is
        // hosted. Lowering this window's level to fix that would drop the shield below
        // `.screenSaver` and other system UI, which isn't acceptable for a screen-blocking app —
        // so the real fix (see `PlannerDragState`) is a plain `DragGesture` that never depends on
        // this window's level at all. This window's construction is unrelated to that fix.
        let hosting = NSHostingView(rootView: makeContentView(for: status))
        hosting.autoresizingMask = [.width, .height]
        hosting.frame = NSRect(origin: .zero, size: screen.frame.size)

        let win = DailyPlanOverlayWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        win.contentView = hosting
        win.explicitUndoManager = unplannedDayUndoManager

        overlay.show(window: win, hidesCursor: Self.hidesCursor(for: status))
    }

    /// `.blocking` is a passive shield (no mouse interaction), so the cursor is hidden as for the
    /// break overlay. `.gap` ("Open Planner" button) and `.unplannedDay` (drag-and-drop planner)
    /// are interactive and need a visible cursor. The shared controller tracks per-window whether it
    /// hid the cursor, so hide/unhide stay balanced across any status transition.
    private static func hidesCursor(for status: DailyPlanScheduler.Status) -> Bool {
        switch status {
        case .blocking: return true
        case .gap, .unplannedDay, .freeTime: return false
        }
    }

    @ViewBuilder
    private func makeContentView(for status: DailyPlanScheduler.Status) -> some View {
        switch status {
        case .unplannedDay:
            let draft = DailyPlanDraft(seedFrom: planManager)
            DailyPlannerView(
                draft: draft,
                calendarProviderFactory: calendarProviderFactory,
                onCommit: { [weak self] in
                    guard let self else { return }
                    // "Commit Plan" is this overlay's only exit (it has no window chrome to
                    // close it another way). If the live plan rolled over to a new day while
                    // this draft was seeded for the old one, `commit` refuses rather than
                    // writing yesterday's blocks into today's plan — but leaving the user
                    // staring at the same now-permanently-stale draft would strand them with no
                    // way forward, in a screen-blocker whose whole point is to never require a
                    // forced quit. Re-present `.unplannedDay` fresh instead: this seeds a brand
                    // new `DailyPlanDraft` from the manager's now-current (post-midnight) plan.
                    if !draft.commit(into: self.planManager) {
                        self.show(for: .unplannedDay)
                    }
                }
            )
        case .gap:
            GapFillerOverlayView(onOpenPlanner: { [weak self] in self?.openPlannerForGap() })
        case .blocking(let block):
            BlockDetailOverlayView(block: block)
        case .freeTime:
            // Unreachable: `show(for:)` routes `.freeTime` to `dismiss()` above. Kept so the
            // switch stays exhaustive if `Status` gains cases later.
            EmptyView()
        }
    }

    /// Opens the real planner as a titled child window of the overlay, so the full-screen shield
    /// stays visible behind it rather than being hidden or replaced. Reuses the existing
    /// `gapPlannerController` if one is already open (a second "Open Planner" click, say) rather
    /// than unconditionally creating a new one: creating a second controller here would
    /// deallocate the first while its window was still on screen, leaving that window with no
    /// delegate (so no discard-confirmation on close) and a dead `weak self` capture in its
    /// "Commit Plan" closure. `show(asChildOf:)` itself no-ops window creation when its window
    /// is already non-nil and just re-orders/re-parents it, so calling it again here on the
    /// existing controller just brings it back to the front.
    private func openPlannerForGap() {
        if let existing = gapPlannerController {
            existing.show(asChildOf: overlay.currentWindow)
            return
        }

        let controller = DailyPlanWindowController(
            planManager: planManager,
            calendarProviderFactory: calendarProviderFactory,
            onClosed: { [weak self] in self?.gapPlannerController = nil }
        )
        gapPlannerController = controller
        controller.show(asChildOf: overlay.currentWindow)
    }
}

/// Borderless overlay window that can still become key/main, so the gap-filler's "Open Planner"
/// button and `DailyPlannerView`'s text fields/drag interactions receive keyboard focus. Unlike
/// `BreakOverlayWindowController`'s window, this one needs no spacebar handling.
private final class DailyPlanOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Set for the `.unplannedDay` presentation so `DailyPlannerView`'s edits have a real
    /// `UndoManager` to register with, guaranteed non-nil rather than whatever the responder
    /// chain would otherwise vend for a borderless window. `nil` for every other status.
    var explicitUndoManager: UndoManager?
    override var undoManager: UndoManager? { explicitUndoManager }
}
