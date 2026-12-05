import Testing
import Foundation
@testable import W8ASec

struct DailyPlanStoreTests {
    @Test func emptyPlanIsUncommittedWithNoBlocks() {
        let plan = DailyPlan.empty(for: Date())
        #expect(plan.committed == false)
        #expect(plan.blocks.isEmpty)
    }

    @Test func saveThenLoadRoundTripsEqualPlan() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let store = DailyPlanStore()
        var plan = DailyPlan.empty(for: Date())
        plan.blocks = [TimeBlock(id: UUID(), title: "Focus", startTime: Date(), endTime: Date().addingTimeInterval(3600), mode: .blocking, sourceItemIdentifier: nil, sourceKind: .none, sourceCalendarIdentifier: nil)]
        plan.committed = true
        try store.save(plan, to: tmp)
        let loaded = store.load(from: tmp)
        #expect(loaded == plan)
    }

    @Test func loadingStaleDateReturnsFreshEmptyPlanForToday() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let store = DailyPlanStore()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        var stale = DailyPlan.empty(for: yesterday)
        stale.committed = true
        try store.save(stale, to: tmp)
        let loaded = store.load(from: tmp)
        #expect(loaded.committed == false)
        #expect(Calendar.current.isDateInToday(loaded.date))
    }

    @Test func loadingMissingFileReturnsFreshEmptyPlanForToday() {
        let store = DailyPlanStore()
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        let loaded = store.load(from: missing)
        #expect(loaded.committed == false)
        #expect(Calendar.current.isDateInToday(loaded.date))
    }
}
