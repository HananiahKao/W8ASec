import Testing
import Foundation
@testable import W8ASec

struct DailyPlanDraftTests {
    private func makeManager() -> DailyPlanManager {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        return DailyPlanManager(fileURL: tmp)
    }

    private func makeStore() -> CalendarDefaultModeStore {
        CalendarDefaultModeStore(userDefaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
    }

    private func makeBlock(title: String = "Block", start: Date = Date()) -> TimeBlock {
        TimeBlock(
            id: UUID(),
            title: title,
            startTime: start,
            endTime: start.addingTimeInterval(1800),
            mode: .allowed,
            sourceItemIdentifier: nil,
            sourceKind: .none,
            sourceCalendarIdentifier: nil
        )
    }

    @Test func seedingCopiesManagerPlanWithNoChanges() {
        let manager = makeManager()
        manager.addBlock(makeBlock(title: "Existing"))

        let draft = DailyPlanDraft(seedFrom: manager)

        #expect(draft.plan == manager.plan)
        #expect(draft.hasChanges == false)
    }

    @Test func addUpdateRemoveAffectDraftOnly() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let block = makeBlock(title: "Gym")
        let managerBefore = manager.plan

        draft.addBlock(block)
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }))
        #expect(draft.hasChanges == true)
        #expect(manager.plan == managerBefore)

        var updated = block
        updated.title = "Workout"
        draft.updateBlock(updated)
        #expect(draft.plan.blocks.first(where: { $0.id == block.id })?.title == "Workout")
        #expect(manager.plan == managerBefore)

        draft.removeBlock(id: block.id)
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }) == false)
        #expect(manager.plan == managerBefore)
    }

    @Test func syncCalendarEventsMergesIntoDraftOnly() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let managerBefore = manager.plan
        let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: Date(), endTime: Date().addingTimeInterval(1800), calendarIdentifier: "cal-1")

        draft.syncCalendarEvents([item], defaultModeStore: makeStore())

        #expect(draft.plan.blocks.count == 1)
        #expect(draft.plan.blocks.first?.sourceItemIdentifier == "evt-1")
        #expect(draft.hasChanges == true)
        #expect(manager.plan == managerBefore)
    }

    @Test func commitWritesDraftBlocksToManagerAndClearsChanges() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let block = makeBlock(title: "Gym")
        draft.addBlock(block)

        draft.commit(into: manager)

        #expect(manager.plan.blocks == draft.plan.blocks)
        #expect(manager.plan.blocks.contains(where: { $0.id == block.id }))
        #expect(manager.plan.committed == true)
        #expect(draft.hasChanges == false)
    }

    @Test func commitIsNoOpWhenManagerRolledToAnotherDay() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        draft.addBlock(makeBlock(title: "Gym"))
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        manager.reloadIfNewDay(now: tomorrow)
        let managerBefore = manager.plan

        draft.commit(into: manager)

        #expect(manager.plan == managerBefore)
        #expect(manager.plan.blocks.isEmpty)
        #expect(manager.plan.committed == false)
        #expect(draft.hasChanges == true)
    }
}
