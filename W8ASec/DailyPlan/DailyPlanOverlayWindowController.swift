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
        overlay.dismiss(completion: nil)
    }

    /// Immediate, unanimated teardown (sleep/wake), cancelling any queued transition. Any fade
    /// already in flight finds its window gone and no-ops.
    func forceDismiss() {
        pendingStatus = nil
        overlay.forceDismiss()
    }

    private func presentWindow(for status: DailyPlanScheduler.Status) {
        guard let screen = NSScreen.main else { return }

        // The old presentation (if any) is being replaced — release its explicit undo manager
        // now rather than waiting on ARC, since it self-retains via any unconsumed action.
        unplannedDayUndoManager?.removeAllActions()
        unplannedDayUndoManager = nil
        if status == .unplannedDay {
            unplannedDayUndoManager = UndoManager()
        }

        let hosting = NSHostingView(rootView: makeContentView(for: status))
        hosting.autoresizingMask = [.width, .height]
        hosting.frame = screen.frame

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
                    draft.commit(into: self.planManager)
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
    /// stays visible behind it rather than being hidden or replaced. Fresh `DailyPlanWindowController`
    /// per call: each gap presentation gets its own instance rather than reusing one across opens.
    private func openPlannerForGap() {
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
