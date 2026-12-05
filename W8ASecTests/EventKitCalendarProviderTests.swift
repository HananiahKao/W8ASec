import Testing
import EventKit
@testable import W8ASec

struct EventKitCalendarProviderTests {
    @Test func fullAccessStatusAllowsFetch() {
        #expect(EventKitCalendarProvider.statusAllowsFetch(.fullAccess) == true)
    }

    @Test func deniedOrNotDeterminedStatusesDoNotAllowFetch() {
        #expect(EventKitCalendarProvider.statusAllowsFetch(.denied) == false)
        #expect(EventKitCalendarProvider.statusAllowsFetch(.notDetermined) == false)
        #expect(EventKitCalendarProvider.statusAllowsFetch(.restricted) == false)
    }
}

struct EventKitAllDayAndReminderWindowTests {
    @Test func allDayEventIsSkipped() {
        let event = EKEvent(eventStore: EKEventStore())
        event.title = "Birthday"
        event.isAllDay = true
        event.startDate = Calendar.current.startOfDay(for: Date())
        event.endDate = Calendar.current.date(byAdding: .day, value: 1, to: event.startDate)
        #expect(EventKitCalendarProvider.scheduleItem(from: event) == nil)
    }

    @Test func reminderFetchWindowStartsAtStartOfDayNotNow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 15, minute: 42))!
        let expected = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 0, minute: 0))!

        let start = EventKitReminderProvider.fetchWindowStart(now: now, calendar: calendar)

        #expect(start == expected)
        // A reminder due earlier today (e.g. 9am) or a date-only "due today" reminder (local
        // midnight) falls inside the fetch window.
        let dueEarlierToday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 9))!
        #expect(start <= dueEarlierToday)
        #expect(dueEarlierToday < now)
    }
}
