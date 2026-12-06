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

    func addBlock(_ block: TimeBlock) { plan.addBlock(block) }
    func removeBlock(id: UUID) { plan.removeBlock(id: id) }
    func updateBlock(_ block: TimeBlock) { plan.updateBlock(block) }
    func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore) {
        plan.syncCalendarEvents(items, defaultModeStore: defaultModeStore)
    }
}
