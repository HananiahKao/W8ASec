import Foundation

struct DailyPlan: Codable, Equatable {
    /// Normalized to start-of-day in `Calendar.current`.
    var date: Date
    var blocks: [TimeBlock]
    var committed: Bool

    static func empty(for date: Date = Date()) -> DailyPlan {
        DailyPlan(
            date: Calendar.current.startOfDay(for: date),
            blocks: [],
            committed: false
        )
    }

    mutating func addBlock(_ block: TimeBlock) {
        blocks.append(block)
    }

    mutating func removeBlock(id: UUID) {
        blocks.removeAll { $0.id == id }
    }

    mutating func updateBlock(_ block: TimeBlock) {
        guard let index = blocks.firstIndex(where: { $0.id == block.id }) else { return }
        blocks[index] = block
    }

    /// Manual/reminder blocks (`sourceKind != .event`) are the user deliberately overriding
    /// whatever a synced calendar event says for that time, so they win over event blocks
    /// outright — otherwise a Free Time block dropped on top of a blocking event could never
    /// take priority, since the event block remains in the plan alongside it. Only within the
    /// same tier does `.blocking` take priority (covers two manual blocks or two event blocks
    /// overlapping, which shouldn't normally happen but should still resolve deterministically).
    func block(covering date: Date) -> TimeBlock? {
        let covering = blocks.filter { $0.startTime <= date && date < $0.endTime }
        guard !covering.isEmpty else { return nil }

        let overrides = covering.filter { $0.sourceKind != .event }
        let tier = overrides.isEmpty ? covering : overrides

        if let blocking = tier.first(where: { $0.mode == .blocking }) {
            return blocking
        }
        return tier.sorted { $0.startTime < $1.startTime }.first
    }

    /// Merges fetched calendar events into the plan: existing blocks matched by
    /// `sourceItemIdentifier` have their `title`/`startTime`/`endTime` refreshed but keep
    /// whatever `mode` the user already set (preserves overrides across re-syncs). Unseen
    /// items become new blocks using the calendar's default mode. Blocks for items no longer
    /// present in `items` are deliberately left alone, so a transient fetch failure (or a
    /// filtered-out calendar) doesn't wipe plan data.
    /// `makeID` lets a caller control the id assigned to a newly-created block (default: a fresh
    /// random one) — `DailyPlanDraft.syncCalendarEvents` uses this to keep a new event block's id
    /// identical between `plan` and `seededPlan` so a sync with no user edits doesn't register as
    /// a change merely because two independent `UUID()` calls produced different ids.
    mutating func syncCalendarEvents(
        _ items: [ScheduleItem],
        defaultModeStore: CalendarDefaultModeStore,
        makeID: (ScheduleItem) -> UUID = { _ in UUID() }
    ) {
        for item in items {
            guard let startTime = item.startTime else { continue }
            let endTime = item.endTime ?? startTime.addingTimeInterval(3600)

            if let index = blocks.firstIndex(where: { $0.sourceItemIdentifier == item.id }) {
                blocks[index].title = item.title
                blocks[index].startTime = startTime
                blocks[index].endTime = endTime
            } else {
                let block = TimeBlock(
                    id: makeID(item),
                    title: item.title,
                    startTime: startTime,
                    endTime: endTime,
                    mode: defaultModeStore.defaultMode(for: item.calendarIdentifier),
                    sourceItemIdentifier: item.id,
                    sourceKind: .event,
                    sourceCalendarIdentifier: item.calendarIdentifier
                )
                blocks.append(block)
            }
        }
    }
}
