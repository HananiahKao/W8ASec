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
