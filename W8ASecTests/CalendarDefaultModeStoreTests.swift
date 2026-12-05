import Testing
import Foundation
@testable import W8ASec

struct CalendarDefaultModeStoreTests {
    private func makeStore() -> CalendarDefaultModeStore {
        let suiteName = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return CalendarDefaultModeStore(userDefaults: defaults)
    }

    @Test func unsetCalendarFallsBackToBlocking() {
        let store = makeStore()
        #expect(store.defaultMode(for: "unknown-cal") == .blocking)
    }

    @Test func settingThenReadingReturnsSetMode() {
        let store = makeStore()
        store.setDefaultMode(.allowed, for: "courses-cal")
        #expect(store.defaultMode(for: "courses-cal") == .allowed)
        #expect(store.defaultMode(for: "other-cal") == .blocking)
    }

    @Test func settingPersistsAcrossStoreInstancesOnSameDefaults() {
        let suiteName = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        CalendarDefaultModeStore(userDefaults: defaults).setDefaultMode(.allowed, for: "courses-cal")
        #expect(CalendarDefaultModeStore(userDefaults: defaults).defaultMode(for: "courses-cal") == .allowed)
    }
}
