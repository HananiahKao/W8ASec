import Foundation

/// Persists the default blocking mode chosen for each calendar, keyed by calendar identifier.
final class CalendarDefaultModeStore {
    private let userDefaults: UserDefaults
    private let key: String

    init(userDefaults: UserDefaults = .standard, key: String = "dailyPlan.calendarDefaultModes") {
        self.userDefaults = userDefaults
        self.key = key
    }

    func defaultMode(for calendarIdentifier: String) -> TimeBlock.Mode {
        loadModes()[calendarIdentifier] ?? .blocking
    }

    func setDefaultMode(_ mode: TimeBlock.Mode, for calendarIdentifier: String) {
        var modes = loadModes()
        modes[calendarIdentifier] = mode
        if let data = try? JSONEncoder().encode(modes) {
            userDefaults.set(data, forKey: key)
        }
    }

    private func loadModes() -> [String: TimeBlock.Mode] {
        guard let data = userDefaults.data(forKey: key),
              let modes = try? JSONDecoder().decode([String: TimeBlock.Mode].self, from: data) else {
            return [:]
        }
        return modes
    }
}
