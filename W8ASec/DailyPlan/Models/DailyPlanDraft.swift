import Combine
import Foundation

/// In-memory scratch copy of the day's plan. Edits go here and never touch the persisted
/// `DailyPlanManager` until `commit(into:)`, which is a blind swap of the blocks.
final class DailyPlanDraft: ObservableObject {
    @Published private(set) var plan: DailyPlan
    private var seededPlan: DailyPlan

    init(seedFrom manager: DailyPlanManager) {
        plan = manager.plan
        seededPlan = manager.plan
    }

    var hasChanges: Bool { plan != seededPlan }

    /// No-op (returning `false`) if the manager has rolled over to a different day than this
    /// draft was seeded for, so a stale draft can never write yesterday's blocks into today's
    /// plan. Callers MUST check the return value: silently treating `false` as success leaves
    /// whatever UI only exits via a successful commit (the `.unplannedDay` overlay, in
    /// particular) with no way forward — see `DailyPlanOverlayWindowController`'s `.unplannedDay`
    /// `onCommit` and `DailyPlanWindowController`'s `onCommit`/`windowShouldClose`, both of which
    /// re-present or keep the window open rather than closing when this returns `false`.
    @discardableResult
    func commit(into manager: DailyPlanManager) -> Bool {
        guard Calendar.current.isDate(plan.date, inSameDayAs: manager.plan.date) else { return false }
        manager.applyDraft(plan)
        plan = manager.plan
        seededPlan = manager.plan
        return true
    }

    /// The one piece of genuinely subtle algorithm in this plan: `registerUndo` captures
    /// `previous` and this same `undoManager` in its handler. When that handler runs — whether
    /// because the user chose Undo or Redo — it calls `setPlanUndoably` again, which (a) flips
    /// `plan` back to the captured value and (b) registers *another* undo action restoring the
    /// value that was current before the flip. `UndoManager` automatically routes a
    /// registration made while it is performing an undo onto its redo stack (and vice versa), so
    /// this single recursive method is sufficient for both directions without any separate redo
    /// bookkeeping.
    func setPlanUndoably(_ newPlan: DailyPlan, undoManager: UndoManager?) {
        guard newPlan != plan else { return }
        let previous = plan
        plan = newPlan
        undoManager?.registerUndo(withTarget: self) { target in
            target.setPlanUndoably(previous, undoManager: undoManager)
        }
    }

    func addBlock(_ block: TimeBlock, undoManager: UndoManager?) {
        var updated = plan
        updated.addBlock(block)
        setPlanUndoably(updated, undoManager: undoManager)
    }

    func removeBlock(id: UUID, undoManager: UndoManager?) {
        var updated = plan
        updated.removeBlock(id: id)
        setPlanUndoably(updated, undoManager: undoManager)
    }

    func updateBlock(_ block: TimeBlock, undoManager: UndoManager?) {
        var updated = plan
        updated.updateBlock(block)
        setPlanUndoably(updated, undoManager: undoManager)
    }

    /// Applied to `seededPlan` as well as `plan` so a sync with no other edits never shows up as
    /// a change — otherwise simply opening and closing the planner, with zero user edits, would
    /// trigger the "save changes?" alert whenever the calendar had moved since the live plan was
    /// last committed. Syncing `seededPlan` independently (rather than just copying `plan`'s
    /// result over) matters for an existing event block the user has already re-moded: that edit
    /// lives only in `plan`, and a plain copy would silently fold it into the baseline too,
    /// making it vanish on close. New event blocks get the identical id in both copies — sync
    /// `seededPlan` first, then hand `plan`'s sync a `makeID` that reuses the id `seededPlan`
    /// just picked for the same `ScheduleItem` — so a freshly-synced event with no user edit
    /// compares equal between `plan` and `seededPlan` instead of differing only by `UUID()`.
    func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore) {
        seededPlan.syncCalendarEvents(items, defaultModeStore: defaultModeStore)
        // `uniquingKeysWith` (not `uniqueKeysWithValues`), because `items` can legitimately
        // contain two entries with the same `id` — a recurring EventKit event can report more
        // than one occurrence today under the same identifier, and a Google event can appear
        // once per calendar it's shared into. `DailyPlan.syncCalendarEvents` already tolerates
        // that (the second occurrence just re-updates the same block); this map must too, rather
        // than crashing the whole app on every planner open whenever that happens.
        let seededIDsByItemID = Dictionary(
            items.compactMap { item -> (String, UUID)? in
                guard let block = seededPlan.blocks.first(where: { $0.sourceItemIdentifier == item.id }) else { return nil }
                return (item.id, block.id)
            },
            uniquingKeysWith: { first, _ in first }
        )
        plan.syncCalendarEvents(
            items,
            defaultModeStore: defaultModeStore,
            makeID: { item in seededIDsByItemID[item.id] ?? UUID() }
        )
    }
}
