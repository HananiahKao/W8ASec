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

        draft.addBlock(block, undoManager: nil)
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }))
        #expect(draft.hasChanges == true)
        #expect(manager.plan == managerBefore)

        var updated = block
        updated.title = "Workout"
        draft.updateBlock(updated, undoManager: nil)
        #expect(draft.plan.blocks.first(where: { $0.id == block.id })?.title == "Workout")
        #expect(manager.plan == managerBefore)

        draft.removeBlock(id: block.id, undoManager: nil)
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
        draft.addBlock(block, undoManager: nil)

        draft.commit(into: manager)

        #expect(manager.plan.blocks == draft.plan.blocks)
        #expect(manager.plan.blocks.contains(where: { $0.id == block.id }))
        #expect(manager.plan.committed == true)
        #expect(draft.hasChanges == false)
    }

    @Test func commitIsNoOpWhenManagerRolledToAnotherDay() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        draft.addBlock(makeBlock(title: "Gym"), undoManager: nil)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        manager.reloadIfNewDay(now: tomorrow)
        let managerBefore = manager.plan

        draft.commit(into: manager)

        #expect(manager.plan == managerBefore)
        #expect(manager.plan.blocks.isEmpty)
        #expect(manager.plan.committed == false)
        #expect(draft.hasChanges == true)
    }

    /// Each logical user edit is wrapped in its own undo group so a single `undo()` reverts
    /// exactly that edit, mirroring how the real UI will group an edit. `groupsByEvent` is
    /// disabled because a synchronous test never spins the run loop to close the default
    /// per-event group automatically.
    private func makeUndoManager() -> UndoManager {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        return undoManager
    }

    @Test func addBlockUndoRedoRoundTrips() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let undoManager = makeUndoManager()
        let before = draft.plan
        let block = makeBlock(title: "Gym")

        undoManager.beginUndoGrouping()
        draft.addBlock(block, undoManager: undoManager)
        undoManager.endUndoGrouping()
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }))

        undoManager.undo()
        #expect(draft.plan == before)
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }) == false)

        undoManager.redo()
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }))
    }

    @Test func removeBlockUndoRedoRoundTrips() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let block = makeBlock(title: "Gym")
        draft.addBlock(block, undoManager: nil)
        let afterAdd = draft.plan
        let undoManager = makeUndoManager()

        undoManager.beginUndoGrouping()
        draft.removeBlock(id: block.id, undoManager: undoManager)
        undoManager.endUndoGrouping()
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }) == false)

        undoManager.undo()
        #expect(draft.plan == afterAdd)
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }))

        undoManager.redo()
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }) == false)
    }

    /// The Review Focus item: add a block, then edit it via `setPlanUndoably` (simulating a
    /// popover session committing its changes), then undo twice / redo twice. Each intermediate
    /// state is asserted, not just the endpoints, because a grouping bug would otherwise let a
    /// single `undo()` revert both steps and still pass if only the final state were checked.
    @Test func addThenEditCompoundUndoRedoSequence() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let undoManager = makeUndoManager()
        let before = draft.plan
        let block = makeBlock(title: "Gym")

        undoManager.beginUndoGrouping()
        draft.addBlock(block, undoManager: undoManager)
        undoManager.endUndoGrouping()
        let afterAdd = draft.plan
        #expect(afterAdd.blocks.first(where: { $0.id == block.id })?.title == "Gym")

        var edited = block
        edited.title = "Workout"
        var planWithAEdited = afterAdd
        planWithAEdited.updateBlock(edited)

        undoManager.beginUndoGrouping()
        draft.setPlanUndoably(planWithAEdited, undoManager: undoManager)
        undoManager.endUndoGrouping()
        #expect(draft.plan.blocks.first(where: { $0.id == block.id })?.title == "Workout")

        // Undo #1: revert the edit, block is back to "Gym".
        undoManager.undo()
        #expect(draft.plan == afterAdd)
        #expect(draft.plan.blocks.first(where: { $0.id == block.id })?.title == "Gym")
        #expect(undoManager.canUndo)

        // Undo #2: revert the add, block is gone and plan matches the pre-add state.
        undoManager.undo()
        #expect(draft.plan == before)
        #expect(draft.plan.blocks.contains(where: { $0.id == block.id }) == false)
        #expect(undoManager.canUndo == false)

        // Redo #1: replay the add.
        undoManager.redo()
        #expect(draft.plan == afterAdd)
        #expect(draft.plan.blocks.first(where: { $0.id == block.id })?.title == "Gym")
        #expect(undoManager.canRedo)

        // Redo #2: replay the edit.
        undoManager.redo()
        #expect(draft.plan == planWithAEdited)
        #expect(draft.plan.blocks.first(where: { $0.id == block.id })?.title == "Workout")
        #expect(undoManager.canRedo == false)
    }

    @Test func noOpMutationRegistersNoUndoAction() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let block = makeBlock(title: "Gym")
        draft.addBlock(block, undoManager: nil)
        let undoManager = makeUndoManager()

        draft.updateBlock(block, undoManager: undoManager)

        #expect(undoManager.canUndo == false)
    }
}
