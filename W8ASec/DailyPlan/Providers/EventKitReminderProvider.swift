import Foundation
import EventKit

final class EventKitReminderProvider: ReminderProvider {
    private let eventStore: EKEventStore

    init(eventStore: EKEventStore = EKEventStore()) {
        self.eventStore = eventStore
    }

    func requestAccess() async -> Bool {
        do {
            return try await eventStore.requestFullAccessToReminders()
        } catch {
            return false
        }
    }

    /// Lower bound of the reminder fetch: the start of today, not "now", so reminders due earlier
    /// today and date-only "due today" reminders (which resolve to local midnight) are included.
    nonisolated static func fetchWindowStart(now: Date, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: now)
    }

    func fetchReminders(dueBy: Date) async throws -> [ScheduleItem] {
        guard EventKitCalendarProvider.statusAllowsFetch(EKEventStore.authorizationStatus(for: .reminder)) else {
            throw ScheduleProviderError.accessDenied
        }

        let predicate = eventStore.predicateForIncompleteReminders(
            withDueDateStarting: Self.fetchWindowStart(now: Date()),
            ending: dueBy,
            calendars: nil
        )

        let reminders: [EKReminder] = await withCheckedContinuation { continuation in
            eventStore.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: reminders ?? [])
            }
        }

        return reminders.map { reminder in
            ScheduleItem(
                id: reminder.calendarItemIdentifier,
                kind: .reminder,
                title: reminder.title,
                startTime: reminder.dueDateComponents?.date,
                endTime: nil,
                calendarIdentifier: reminder.calendar.calendarIdentifier
            )
        }
    }
}
