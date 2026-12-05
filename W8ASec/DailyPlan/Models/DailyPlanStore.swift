import Foundation

struct DailyPlanStore {
    /// Application Support/W8ASec/dailyPlan.json
    static let defaultFileURL: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base
            .appendingPathComponent("W8ASec", isDirectory: true)
            .appendingPathComponent("dailyPlan.json")
    }()

    /// Returns the stored plan only if it belongs to today. Missing, unreadable,
    /// or stale plans yield a fresh empty plan for today.
    func load(from url: URL = DailyPlanStore.defaultFileURL) -> DailyPlan {
        guard
            let data = try? Data(contentsOf: url),
            let plan = try? JSONDecoder().decode(DailyPlan.self, from: data),
            Calendar.current.isDateInToday(plan.date)
        else {
            return DailyPlan.empty(for: Date())
        }
        return plan
    }

    func save(_ plan: DailyPlan, to url: URL = DailyPlanStore.defaultFileURL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(plan)
        try data.write(to: url, options: .atomic)
    }
}
