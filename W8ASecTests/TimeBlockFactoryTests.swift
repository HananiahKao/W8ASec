import Testing
import Foundation
@testable import W8ASec

struct TimeBlockFactoryTests {
    @Test func itemWithNoExplicitTimeGetsOneHourBlockAtDropTime() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        let item = ScheduleItem(id: "r1", kind: .reminder, title: "Buy milk", startTime: nil, endTime: nil, calendarIdentifier: "cal-1")
        let store = CalendarDefaultModeStore(userDefaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
        let block = TimeBlockFactory.makeBlock(from: item, droppedAtYFraction: 0.5, dayStart: dayStart, defaultModeStore: store)
        #expect(block.startTime == dayStart.addingTimeInterval(12 * 3600))
        #expect(block.endTime == block.startTime.addingTimeInterval(3600))
        #expect(block.sourceItemIdentifier == "r1")
        #expect(block.sourceKind == .reminder)
    }

    @Test func itemModeDefaultsFromCalendarDefaultModeStore() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        let item = ScheduleItem(id: "r2", kind: .reminder, title: "Prep slides", startTime: nil, endTime: nil, calendarIdentifier: "courses-cal")
        let store = CalendarDefaultModeStore(userDefaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
        store.setDefaultMode(.allowed, for: "courses-cal")
        let block = TimeBlockFactory.makeBlock(from: item, droppedAtYFraction: 0.3, dayStart: dayStart, defaultModeStore: store)
        #expect(block.mode == .allowed)
    }
}
