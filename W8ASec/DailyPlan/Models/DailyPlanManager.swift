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
        plan.blocks.append(block)
        persist()
    }

    func removeBlock(id: UUID) {
        plan.blocks.removeAll { $0.id == id }
        persist()
    }

    func updateBlock(_ block: TimeBlock) {
        guard let index = plan.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        plan.blocks[index] = block
        persist()
    }

    func commit() {
        plan.committed = true
        persist()
    }

    func reloadIfNewDay(now: Date = Date()) {
        guard !Calendar.current.isDate(plan.date, inSameDayAs: now) else { return }
        plan = DailyPlan.empty(for: now)
        persist()
    }

    /// Manual/reminder blocks (`sourceKind != .event`) are the user deliberately overriding
    /// whatever a synced calendar event says for that time, so they win over event blocks
    /// outright — otherwise a Free Time block dropped on top of a blocking event could never
    /// take priority, since the event block remains in the plan alongside it. Only within the
    /// same tier does `.blocking` take priority (covers two manual blocks or two event blocks
    /// overlapping, which shouldn't normally happen but should still resolve deterministically).
    func block(covering date: Date) -> TimeBlock? {
        let covering = plan.blocks.filter { $0.startTime <= date && date < $0.endTime }
        guard !covering.isEmpty else { return nil }

        let overrides = covering.filter { $0.sourceKind != .event }
        let tier = overrides.isEmpty ? covering : overrides

        if let blocking = tier.first(where: { $0.mode == .blocking }) {
            return blocking
        }
        return tier.sorted { $0.startTime < $1.startTime }.first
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
    /// Merges fetched calendar events into the plan: existing blocks matched by
    /// `sourceItemIdentifier` have their `title`/`startTime`/`endTime` refreshed but keep
    /// whatever `mode` the user already set (preserves overrides across re-syncs). Unseen
    /// items become new blocks using the calendar's default mode. Blocks for items no longer
    /// present in `items` are deliberately left alone, so a transient fetch failure (or a
    /// filtered-out calendar) doesn't wipe plan data.
    func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore) {
        for item in items {
            guard let startTime = item.startTime else { continue }
            let endTime = item.endTime ?? startTime.addingTimeInterval(3600)

            if let index = plan.blocks.firstIndex(where: { $0.sourceItemIdentifier == item.id }) {
                plan.blocks[index].title = item.title
                plan.blocks[index].startTime = startTime
                plan.blocks[index].endTime = endTime
            } else {
                let block = TimeBlock(
                    id: UUID(),
                    title: item.title,
                    startTime: startTime,
                    endTime: endTime,
                    mode: defaultModeStore.defaultMode(for: item.calendarIdentifier),
                    sourceItemIdentifier: item.id,
                    sourceKind: .event,
                    sourceCalendarIdentifier: item.calendarIdentifier
                )
                plan.blocks.append(block)
            }
        }
        persist()
    }
}
