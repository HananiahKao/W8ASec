import Combine
import Foundation

final class DailyPlanManager: ObservableObject {
    @Published private(set) var plan: DailyPlan

    private let store: DailyPlanStore
    private let fileURL: URL

    init(store: DailyPlanStore = DailyPlanStore(), fileURL: URL = DailyPlanStore.defaultFileURL) {
        self.store = store
        self.fileURL = fileURL
        self.plan = store.load(from: fileURL)
    }

    func addBlock(_ block: TimeBlock) {
        plan.addBlock(block)
        persist()
    }

    func removeBlock(id: UUID) {
        plan.removeBlock(id: id)
        persist()
    }

    func updateBlock(_ block: TimeBlock) {
        plan.updateBlock(block)
        persist()
    }

    func commit() {
        plan.committed = true
        persist()
    }

    /// Replaces the live blocks with a draft's blocks and marks the plan committed, persisting once.
    func applyDraft(_ draftPlan: DailyPlan) {
        plan.blocks = draftPlan.blocks
        plan.committed = true
        persist()
    }

    func reloadIfNewDay(now: Date = Date()) {
        guard !Calendar.current.isDate(plan.date, inSameDayAs: now) else { return }
        plan = DailyPlan.empty(for: now)
        persist()
    }

    func block(covering date: Date) -> TimeBlock? {
        plan.block(covering: date)
    }

    /// Earliest `startTime` of any block strictly after `date`, used to cap a "Mark as Free
    /// Time" block so it doesn't run past something already on the plan.
    func nextBlockStart(after date: Date) -> Date? {
        plan.blocks
            .map(\.startTime)
            .filter { $0 > date }
            .min()
    }

    private func persist() {
        do {
            try store.save(plan, to: fileURL)
        } catch {
            #if DEBUG
            print("DailyPlanManager: failed to save plan: \(error)")
            #endif
        }
    }
}

extension DailyPlanManager {
    func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore) {
        plan.syncCalendarEvents(items, defaultModeStore: defaultModeStore)
        persist()
    }
}
