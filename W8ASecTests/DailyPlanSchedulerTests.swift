import Testing
import Foundation
@testable import W8ASec

struct DailyPlanSchedulerTests {
    @Test func uncommittedPlanIsUnplannedDay() {
        let manager = DailyPlanManager(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let scheduler = DailyPlanScheduler(planManager: manager)
        scheduler.evaluateNow(now: Date())
        #expect(scheduler.status == .unplannedDay)
    }

    @Test func committedPlanWithNoCoveringBlockIsGap() {
        let manager = DailyPlanManager(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        manager.commit()
        let scheduler = DailyPlanScheduler(planManager: manager)
        scheduler.evaluateNow(now: Date())
        #expect(scheduler.status == .gap)
    }

    @Test func committedPlanWithAllowedBlockCoveringNowIsFreeTime() {
        let manager = DailyPlanManager(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let now = Date()
        manager.addBlock(TimeBlock(id: UUID(), title: "Lunch", startTime: now.addingTimeInterval(-60), endTime: now.addingTimeInterval(60), mode: .freeTime, sourceItemIdentifier: nil, sourceKind: .none, sourceCalendarIdentifier: nil))
        manager.commit()
        let scheduler = DailyPlanScheduler(planManager: manager)
        scheduler.evaluateNow(now: now)
        #expect(scheduler.status == .freeTime)
    }

    @Test func committedPlanWithBlockingBlockCoveringNowIsBlocking() {
        let manager = DailyPlanManager(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let now = Date()
        let block = TimeBlock(id: UUID(), title: "Standup", startTime: now.addingTimeInterval(-60), endTime: now.addingTimeInterval(60), mode: .blocking, sourceItemIdentifier: nil, sourceKind: .none, sourceCalendarIdentifier: nil)
        manager.addBlock(block)
        manager.commit()
        let scheduler = DailyPlanScheduler(planManager: manager)
        scheduler.evaluateNow(now: now)
        #expect(scheduler.status == .blocking(block))
    }

    @Test func evaluateNowAcrossMidnightRollsOverToUnplannedDay() {
        let manager = DailyPlanManager(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        manager.commit()
        let scheduler = DailyPlanScheduler(planManager: manager)
        scheduler.evaluateNow(now: Date())
        #expect(scheduler.status == .gap)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        scheduler.evaluateNow(now: tomorrow)
        #expect(scheduler.status == .unplannedDay)
    }

    @Test func onStatusChangeFiresOnlyWhenStatusChanges() {
        let manager = DailyPlanManager(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        var changeCount = 0
        let scheduler = DailyPlanScheduler(planManager: manager, onStatusChange: { _ in changeCount += 1 })
        scheduler.evaluateNow(now: Date())
        scheduler.evaluateNow(now: Date())
        #expect(changeCount == 1)
    }
}
