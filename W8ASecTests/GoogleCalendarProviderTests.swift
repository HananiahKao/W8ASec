import Testing
import Foundation
@testable import W8ASec

struct GoogleCalendarProviderTests {
    private struct Boom: Error {}

    @Test func allDayEventsAreSkippedAndTimedEventsKept() throws {
        let json = """
        {
          "items": [
            { "id": "allday", "status": "confirmed", "summary": "Holiday",
              "start": { "date": "2026-12-05" }, "end": { "date": "2026-12-06" } },
            { "id": "timed", "status": "confirmed", "summary": "Standup",
              "start": { "dateTime": "2026-12-05T09:00:00Z" }, "end": { "dateTime": "2026-12-05T09:15:00Z" } }
          ]
        }
        """
        let page = try JSONDecoder().decode(EventsResponse.self, from: Data(json.utf8))
        let items = (page.items ?? []).compactMap { GoogleCalendarProvider.scheduleItem(from: $0, calendarID: "cal") }

        #expect(items.count == 1)
        #expect(items.first?.id == "cal#timed")
        #expect(items.first?.title == "Standup")
        #expect(items.first?.startTime == ISO8601DateFormatter().date(from: "2026-12-05T09:00:00Z"))
    }

    @MainActor
    @Test func oneFailingCalendarIsSkippedAndOthersReturned() async throws {
        let ok = ScheduleItem(id: "a#1", kind: .event, title: "A", startTime: Date(), endTime: nil, calendarIdentifier: "a")
        let ok2 = ScheduleItem(id: "c#1", kind: .event, title: "C", startTime: Date(), endTime: nil, calendarIdentifier: "c")

        let items = try await GoogleCalendarProvider.collectItems(calendarIDs: ["a", "b", "c"]) { id in
            switch id {
            case "a": return [ok]
            case "b": throw ScheduleProviderError.networkFailure
            default: return [ok2]
            }
        }

        #expect(items == [ok, ok2])
    }

    @MainActor
    @Test func everyCalendarFailingRethrowsInsteadOfReturningEmpty() async {
        await #expect(throws: ScheduleProviderError.accessDenied) {
            _ = try await GoogleCalendarProvider.collectItems(calendarIDs: ["a", "b"]) { _ in
                throw ScheduleProviderError.accessDenied
            }
        }
    }

    @MainActor
    @Test func noCalendarsReturnsEmptyWithoutThrowing() async throws {
        let items = try await GoogleCalendarProvider.collectItems(calendarIDs: []) { _ in throw Boom() }
        #expect(items.isEmpty)
    }
}
