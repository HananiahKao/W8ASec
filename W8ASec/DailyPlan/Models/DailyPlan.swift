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
}
