import CoreGraphics
import Foundation

/// Builds a `TimeBlock` from a dropped reminder `ScheduleItem`. Calendar events never flow
/// through this factory — they're synced directly by `DailyPlanManager.syncCalendarEvents`.
enum TimeBlockFactory {
    static func makeBlock(
        from item: ScheduleItem,
        droppedAtYFraction fraction: CGFloat,
        dayStart: Date,
        defaultModeStore: CalendarDefaultModeStore
    ) -> TimeBlock {
        let startTime = TimeGridMath.time(forYFraction: fraction, dayStart: dayStart, snappingToMinutes: 15)
        let endTime: Date
        if let itemEndTime = item.endTime {
            endTime = max(itemEndTime, startTime.addingTimeInterval(60))
        } else {
            endTime = startTime.addingTimeInterval(3600)
        }

        return TimeBlock(
            id: UUID(),
            title: item.title,
            startTime: startTime,
            endTime: endTime,
            mode: defaultModeStore.defaultMode(for: item.calendarIdentifier),
            sourceItemIdentifier: item.id,
            sourceKind: .reminder,
            sourceCalendarIdentifier: item.calendarIdentifier
        )
    }
}
