import Foundation

protocol CalendarProvider {
    var providerID: String { get }
    func requestAccess() async -> Bool
    func fetchTodayEvents() async throws -> [ScheduleItem]
    func calendars() async throws -> [ScheduleCalendar]
}
