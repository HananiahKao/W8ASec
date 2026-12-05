import Foundation
import EventKit

final class EventKitCalendarProvider: CalendarProvider {
    let providerID = "apple"

    private let eventStore: EKEventStore

    init(eventStore: EKEventStore = EKEventStore()) {
        self.eventStore = eventStore
    }

    static func statusAllowsFetch(_ status: EKAuthorizationStatus) -> Bool {
        status == .fullAccess
    }

    func requestAccess() async -> Bool {
        do {
            return try await eventStore.requestFullAccessToEvents()
        } catch {
            return false
        }
    }

    func fetchTodayEvents() async throws -> [ScheduleItem] {
        guard Self.statusAllowsFetch(EKEventStore.authorizationStatus(for: .event)) else {
            throw ScheduleProviderError.accessDenied
        }

        let startOfDay = Calendar.current.startOfDay(for: Date())
        let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: startOfDay)
            ?? startOfDay.addingTimeInterval(86_400)

        let predicate = eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        let events = eventStore.events(matching: predicate)

        return events.compactMap(Self.scheduleItem(from:))
    }

    /// Maps an `EKEvent` to a `ScheduleItem`, or `nil` for an all-day event. All-day events
    /// (including the Birthdays/Holidays calendars that `calendars: nil` pulls in) would otherwise
    /// become midnight-to-midnight `TimeBlock`s that, with the `.blocking` default, shield the
    /// whole day — so they're skipped entirely. `isAllDay` is checked before touching the
    /// implicitly-unwrapped `eventIdentifier`/`calendar`.
    nonisolated static func scheduleItem(from event: EKEvent) -> ScheduleItem? {
        guard !event.isAllDay else { return nil }
        return ScheduleItem(
            id: event.eventIdentifier,
            kind: .event,
            title: event.title,
            startTime: event.startDate,
            endTime: event.endDate,
            calendarIdentifier: event.calendar.calendarIdentifier
        )
    }

    func calendars() async throws -> [ScheduleCalendar] {
        eventStore.calendars(for: .event).map { calendar in
            ScheduleCalendar(id: calendar.calendarIdentifier, title: calendar.title)
        }
    }
}
