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

    /// No-op if the manager has rolled over to a different day than this draft was seeded for,
    /// so a stale draft can never write yesterday's blocks into today's plan.
    func commit(into manager: DailyPlanManager) {
        guard Calendar.current.isDate(plan.date, inSameDayAs: manager.plan.date) else { return }
        manager.applyDraft(plan)
        plan = manager.plan
        seededPlan = manager.plan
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

    func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore) {
        plan.syncCalendarEvents(items, defaultModeStore: defaultModeStore)
    }
}
