import Foundation

protocol ReminderProvider {
    func requestAccess() async -> Bool
    func fetchReminders(dueBy: Date) async throws -> [ScheduleItem]
}
