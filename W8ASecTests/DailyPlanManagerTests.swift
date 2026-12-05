import Testing
import Foundation
@testable import W8ASec

struct DailyPlanManagerTests {
    private func makeManager() -> (DailyPlanManager, URL) {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        return (DailyPlanManager(fileURL: tmp), tmp)
    }

    @Test func commitOnEmptyPlanStillMarksCommitted() {
        let (manager, _) = makeManager()
        manager.commit()
        #expect(manager.plan.committed == true)
    }

    @Test func addRemoveUpdateBlockMutatesPlan() {
        let (manager, _) = makeManager()
        let block = TimeBlock(id: UUID(), title: "Gym", startTime: Date(), endTime: Date().addingTimeInterval(1800), mode: .allowed, sourceItemIdentifier: nil, sourceKind: .none, sourceCalendarIdentifier: nil)
        manager.addBlock(block)
        #expect(manager.plan.blocks.contains(where: { $0.id == block.id }))

        var updated = block
        updated.title = "Workout"
        manager.updateBlock(updated)
        #expect(manager.plan.blocks.first(where: { $0.id == block.id })?.title == "Workout")

        manager.removeBlock(id: block.id)
        #expect(manager.plan.blocks.contains(where: { $0.id == block.id }) == false)
    }

    @Test func blockCoveringPrefersBlockingOverOverlappingAllowed() {
        let (manager, _) = makeManager()
        let now = Date()
        let allowed = TimeBlock(id: UUID(), title: "Free", startTime: now.addingTimeInterval(-600), endTime: now.addingTimeInterval(600), mode: .allowed, sourceItemIdentifier: nil, sourceKind: .none, sourceCalendarIdentifier: nil)
        let blocking = TimeBlock(id: UUID(), title: "Meeting", startTime: now.addingTimeInterval(-300), endTime: now.addingTimeInterval(300), mode: .blocking, sourceItemIdentifier: nil, sourceKind: .none, sourceCalendarIdentifier: nil)
        manager.addBlock(allowed)
        manager.addBlock(blocking)
        #expect(manager.block(covering: now)?.id == blocking.id)
    }

    @Test func blockCoveringReturnsNilWhenNothingCovers() {
        let (manager, _) = makeManager()
        #expect(manager.block(covering: Date()) == nil)
    }

    @Test func reloadIfNewDayResetsStaleCommittedPlan() {
        let (manager, _) = makeManager()
        manager.commit()
        #expect(manager.plan.committed == true)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        manager.reloadIfNewDay(now: tomorrow)
        #expect(manager.plan.committed == false)
        #expect(Calendar.current.isDate(manager.plan.date, inSameDayAs: tomorrow))
    }
}
