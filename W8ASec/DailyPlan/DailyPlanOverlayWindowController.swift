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

    /// Fires after the gap-filler mutates the plan ("Mark as Free Time" / "Add a block"), so the
    /// caller can re-evaluate the scheduler immediately instead of waiting for the next tick.
    var onPlanChanged: (() -> Void)?

    /// Set while a dismiss-then-present transition is in flight, so a `show(for:)` that arrives
    /// mid-fade replaces the queued content rather than racing a second animation.
    private var pendingStatus: DailyPlanScheduler.Status?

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

    private func presentWindow(for status: DailyPlanScheduler.Status) {
        // TODO: `FullScreenOverlayWindowController.show(window:)` (Task 8) calls `NSCursor.hide()`
        // unconditionally and only unhides it in `dismiss()`'s fade completion. That's correct for
        // the break overlay (no mouse interaction), but `.gap` (two buttons + an add-block sheet)
        // and `.unplannedDay` (the real `DailyPlannerView`, which needs visible-cursor drag-and-drop)
        // are interactive — a sighted user currently can't see their cursor while clicking/dragging
        // in this content. A real fix needs `NSCursor.hide()`/`unhide()` carefully balanced across
        // the `.blocking` ↔ `.gap`/`.unplannedDay` transition lifecycle (not just "unhide for these
        // two cases," since calls must stay balanced so a later break-overlay show isn't left with
        // a stray hide/unhide). Deliberately not fixed here — flagging so it isn't missed before
        // Task 13 wires the real trigger.
        guard let screen = NSScreen.main else { return }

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

        overlay.show(window: win)
    }

    @ViewBuilder
    private func makeContentView(for status: DailyPlanScheduler.Status) -> some View {
        switch status {
        case .unplannedDay:
            DailyPlannerView(planManager: planManager, calendarProviderFactory: calendarProviderFactory)
        case .gap:
            GapFillerOverlayView(
                onMarkFreeTime: { [weak self] in self?.markFreeTime() },
                onAddBlock: { [weak self] block in
                    self?.planManager.addBlock(block)
                    self?.onPlanChanged?()
                }
            )
        case .blocking(let block):
            BlockDetailOverlayView(block: block)
        case .freeTime:
            // Unreachable: `show(for:)` routes `.freeTime` to `dismiss()` above. Kept so the
            // switch stays exhaustive if `Status` gains cases later.
            EmptyView()
        }
    }

    private func markFreeTime() {
        let now = Date()
        let freeTimeBlock = TimeBlock(
            id: UUID(),
            title: "Free Time",
            startTime: now,
            endTime: now.addingTimeInterval(3600),
            mode: .freeTime,
            sourceItemIdentifier: nil,
            sourceKind: .none,
            sourceCalendarIdentifier: nil
        )
        planManager.addBlock(freeTimeBlock)
        onPlanChanged?()
    }
}

/// Borderless overlay window that can still become key/main, so the gap-filler's sheet and
/// `DailyPlannerView`'s text fields/drag interactions receive keyboard focus. Unlike
/// `BreakOverlayWindowController`'s window, this one needs no spacebar handling.
private final class DailyPlanOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
