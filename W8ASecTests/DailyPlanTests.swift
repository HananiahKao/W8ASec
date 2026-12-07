import Testing
import Foundation
@testable import W8ASec

struct DailyPlanTests {
    private func makeStore() -> CalendarDefaultModeStore {
        CalendarDefaultModeStore(userDefaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
    }

    private func makeBlock(
        id: UUID = UUID(),
        title: String = "Block",
        start: Date,
        end: Date,
        mode: TimeBlock.Mode = .allowed,
        sourceKind: TimeBlock.SourceKind = .none,
        sourceItemIdentifier: String? = nil
    ) -> TimeBlock {
        TimeBlock(
            id: id,
            title: title,
            startTime: start,
            endTime: end,
            mode: mode,
            sourceItemIdentifier: sourceItemIdentifier,
            sourceKind: sourceKind,
            sourceCalendarIdentifier: nil
        )
    }

    @Test func addRemoveUpdateBlockMutatesPlan() {
        var plan = DailyPlan.empty()
        let now = Date()
        let block = makeBlock(title: "Gym", start: now, end: now.addingTimeInterval(1800))

        plan.addBlock(block)
        #expect(plan.blocks.contains(where: { $0.id == block.id }))

        var updated = block
        updated.title = "Workout"
        plan.updateBlock(updated)
        #expect(plan.blocks.first(where: { $0.id == block.id })?.title == "Workout")

        plan.removeBlock(id: block.id)
        #expect(plan.blocks.contains(where: { $0.id == block.id }) == false)
    }

    @Test func updateBlockIgnoresUnknownID() {
        var plan = DailyPlan.empty()
        let now = Date()
        plan.addBlock(makeBlock(title: "Existing", start: now, end: now.addingTimeInterval(1800)))
        let before = plan

        plan.updateBlock(makeBlock(title: "Stranger", start: now, end: now.addingTimeInterval(1800)))
        #expect(plan == before)
    }

    @Test func blockCoveringPrefersBlockingOverOverlappingAllowed() {
        var plan = DailyPlan.empty()
        let now = Date()
        let allowed = makeBlock(title: "Free", start: now.addingTimeInterval(-600), end: now.addingTimeInterval(600), mode: .allowed)
        let blocking = makeBlock(title: "Meeting", start: now.addingTimeInterval(-300), end: now.addingTimeInterval(300), mode: .blocking)
        plan.addBlock(allowed)
        plan.addBlock(blocking)
        #expect(plan.block(covering: now)?.id == blocking.id)
    }

    @Test func blockCoveringPrefersManualOverrideOverOverlappingEvent() {
        var plan = DailyPlan.empty()
        let now = Date()
        let event = makeBlock(
            title: "Meeting",
            start: now.addingTimeInterval(-600),
            end: now.addingTimeInterval(600),
            mode: .blocking,
            sourceKind: .event,
            sourceItemIdentifier: "evt-1"
        )
        let override = makeBlock(
            title: "Free Time",
            start: now.addingTimeInterval(-300),
            end: now.addingTimeInterval(300),
            mode: .allowed,
            sourceKind: .none
        )
        plan.addBlock(event)
        plan.addBlock(override)
        #expect(plan.block(covering: now)?.id == override.id)
    }

    @Test func blockCoveringReturnsNilWhenNothingCovers() {
        let plan = DailyPlan.empty()
        #expect(plan.block(covering: Date()) == nil)
    }

    @Test func syncCalendarEventsAddsNewBlockForUnseenEvent() {
        var plan = DailyPlan.empty()
        let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: Date(), endTime: Date().addingTimeInterval(1800), calendarIdentifier: "cal-1")
        plan.syncCalendarEvents([item], defaultModeStore: makeStore())
        #expect(plan.blocks.count == 1)
        #expect(plan.blocks.first?.sourceItemIdentifier == "evt-1")
    }

    @Test func syncCalendarEventsDoesNotDuplicateOnReSync() {
        var plan = DailyPlan.empty()
        let store = makeStore()
        let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: Date(), endTime: Date().addingTimeInterval(1800), calendarIdentifier: "cal-1")
        plan.syncCalendarEvents([item], defaultModeStore: store)
        plan.syncCalendarEvents([item], defaultModeStore: store)
        #expect(plan.blocks.count == 1)
    }

    @Test func syncCalendarEventsRefreshesTitleAndTimeButPreservesUserOverriddenMode() {
        var plan = DailyPlan.empty()
        let store = makeStore()
        let start = Date()
        let original = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: start, endTime: start.addingTimeInterval(1800), calendarIdentifier: "cal-1")
        plan.syncCalendarEvents([original], defaultModeStore: store)

        var overridden = plan.blocks[0]
        overridden.mode = .allowed
        plan.updateBlock(overridden)

        let moved = ScheduleItem(id: "evt-1", kind: .event, title: "Daily Standup", startTime: start.addingTimeInterval(3600), endTime: start.addingTimeInterval(5400), calendarIdentifier: "cal-1")
        plan.syncCalendarEvents([moved], defaultModeStore: store)

        #expect(plan.blocks.count == 1)
        #expect(plan.blocks[0].title == "Daily Standup")
        #expect(plan.blocks[0].startTime == start.addingTimeInterval(3600))
        #expect(plan.blocks[0].endTime == start.addingTimeInterval(5400))
        #expect(plan.blocks[0].mode == .allowed)
    }
}
