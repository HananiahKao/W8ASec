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

    /// A calendar sync with no other edits must never register as a change — it's part of the
    /// draft's baseline, not something the user did. Otherwise simply opening and closing the
    /// planner (zero edits) would trigger the "save changes?" alert whenever the calendar had
    /// moved since the live plan was last committed, which is exactly the alert path that caused
    /// the original lockout incident.
    @Test func syncCalendarEventsMergesIntoDraftOnlyAndCountsAsNoChange() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let managerBefore = manager.plan
        let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: Date(), endTime: Date().addingTimeInterval(1800), calendarIdentifier: "cal-1")

        draft.syncCalendarEvents([item], defaultModeStore: makeStore())

        #expect(draft.plan.blocks.count == 1)
        #expect(draft.plan.blocks.first?.sourceItemIdentifier == "evt-1")
        #expect(draft.hasChanges == false)
        #expect(manager.plan == managerBefore)
    }

    /// A genuine user edit (re-moding a synced event block) made before a second sync must
    /// survive that sync — the sync only touches title/time on an already-known event, so the
    /// mode override the user already made keeps `plan` and `seededPlan` apart.
    @Test func userModeEditSurvivesASecondCalendarSync() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let store = makeStore()
        // Explicit, known default (store's own default for an unset calendar is `.blocking`,
        // which would make the "edit" below a no-op) so the edit is unambiguously a real change.
        store.setDefaultMode(.allowed, for: "cal-1")
        let start = Date()
        let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: start, endTime: start.addingTimeInterval(1800), calendarIdentifier: "cal-1")

        draft.syncCalendarEvents([item], defaultModeStore: store)
        #expect(draft.hasChanges == false)

        guard var edited = draft.plan.blocks.first(where: { $0.sourceItemIdentifier == "evt-1" }) else {
            Issue.record("expected a synced block for evt-1")
            return
        }
        #expect(edited.mode == .allowed)
        edited.mode = .blocking
        draft.updateBlock(edited, undoManager: nil)
        #expect(draft.hasChanges == true)

        // Re-sync the same item (e.g. the user tapped "Grant Access" again) — the mode override
        // must still be there afterward, and the draft must still show it as a real change.
        draft.syncCalendarEvents([item], defaultModeStore: store)

        #expect(draft.plan.blocks.first(where: { $0.sourceItemIdentifier == "evt-1" })?.mode == .blocking)
        #expect(draft.hasChanges == true)
    }

    /// `items` can legitimately contain two entries with the same `id` (a recurring EventKit
    /// event reporting more than one occurrence today under the same identifier, or one Google
    /// event shared into two calendars). The id-reuse map built while syncing `seededPlan` must
    /// tolerate that instead of crashing on a duplicate-key dictionary build.
    @Test func syncCalendarEventsToleratesDuplicateItemIDsWithoutCrashing() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let store = makeStore()
        let start = Date()
        let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: start, endTime: start.addingTimeInterval(1800), calendarIdentifier: "cal-1")

        draft.syncCalendarEvents([item, item], defaultModeStore: store)

        #expect(draft.plan.blocks.count == 1)
        #expect(draft.hasChanges == false)
    }

    @Test func commitWritesDraftBlocksToManagerAndClearsChanges() {
        let manager = makeManager()
        let draft = DailyPlanDraft(seedFrom: manager)
        let block = makeBlock(title: "Gym")
        draft.addBlock(block, undoManager: nil)

        let committed = draft.commit(into: manager)

        #expect(committed == true)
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

        let committed = draft.commit(into: manager)

        #expect(committed == false)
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
