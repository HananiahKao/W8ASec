# Daily Plan Draft/Commit, Popover Editor, Undo, and "Open Planner" Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make every daily-plan edit (add/update/remove a block, drag a reminder in, calendar sync) happen on an in-memory draft that never touches the live, enforced plan until "Commit Plan" is pressed; replace the block-edit sheet with a live-editing popover backed by `UndoManager`; and replace the gap-filler's direct-write quick actions with an "Open Planner" button that opens the real planner in a separate, closable window layered above the full-screen overlay.

**Architecture:** Move the plan-mutation/query logic that currently lives on `DailyPlanManager` down onto `DailyPlan` itself as plain value-type methods, so both the persisting `DailyPlanManager` (live) and a new non-persisting `DailyPlanDraft` (scratch) can share them without duplicating logic. `DailyPlanDraft` is what `DailyPlannerView` and its children (`TimeGridView`, `UnplacedReminderListView`) edit from now on; `DailyPlanManager` is only touched once, at commit, via a new blind-swap `applyDraft(_:)` method. Undo is implemented as one recursive, symmetric `setPlanUndoably(_:undoManager:)` primitive on `DailyPlanDraft`; every discrete mutation (add/remove) calls it immediately, while the popover's live field edits are buffered in local `@State` and only folded into the draft (as one undo step) when the popover closes. Window-level save/discard is handled by the owning `NSWindowController` (`DailyPlanWindowController`), which now owns the `DailyPlanDraft` and intercepts `windowShouldClose`; it's reused as-is for the gap-filler's new "Open Planner" window, parented to the full-screen overlay via `addChildWindow` instead of a hand-picked window level.

**Tech Stack:** Swift, SwiftUI, AppKit (`NSWindow`/`NSHostingController`/`NSUndoManager`), Swift Testing (`@Test`/`#expect`).

**Spec:** `docs/superpowers/specs/2026-12-06-daily-plan-draft-commit-design.md`

## Global Constraints

- Mode picker labels must read "Allowed", never "Free Time"; block titles/button copy ("Free Time") are unaffected.
- `dailyPlan.json`'s existing format, including the `"freeTime"` -> `.allowed` back-compat decode, must keep working unchanged.
- No multi-day undo history; undo/redo is scoped to one open planner session (window) and does not persist across it closing.
- No confirmation dialog for ordinary field edits inside the popover — only for discarding an entire draft session on close.
- "Skip Next Break" is out of scope; do not touch `BreakOverlayView`/`BreakScheduler`.
- Block editor is a `.popover`, not a `.sheet`; Delete is a plain destructive button, visually separated (e.g. a `Divider()`), never behind its own confirmation dialog.
- Undo/redo is Cmd+Z / Edit menu only — no dedicated on-screen Undo button.
- Calendar sync (on planner open) writes into the draft only, never the live plan.
- Commit is a blind swap of the blocks array — no three-way merge logic.
- "Open Planner" opens the same closable, titled window type used by "Edit Today's Plan", layered as a child window of the full-screen overlay (not a content swap inside the overlay).

## Review Focus

- Closing a planner window (either "Edit Today's Plan" or the gap's "Open Planner") with zero changes must close silently; with changes, it must show the standard Save / Don't Save / Cancel alert.
- `DailyPlanDraft.commit(into:)` must refuse to blind-swap a draft seeded from a different calendar day than the live plan currently holds (day rolled over while the draft was open), rather than overwriting the new day's plan with stale blocks.
- Undo/redo sequencing across a compound action: adding a block via "+", editing one of its fields once, then pressing Cmd+Z twice must remove it entirely and restore the pre-add plan; Cmd+Shift+Z twice must replay both steps.
- Dragging a reminder onto the grid during an open session must write into the draft only — `DailyPlanManager`'s live, persisted plan must be byte-for-byte unchanged until commit.
- Calendar sync on planner-open must merge into the draft only (never the live plan) while still preserving a user-set `mode` override across re-syncs, exactly like the existing live-plan sync behavior.

---

## File Structure

- `W8ASec/DailyPlan/Models/DailyPlan.swift` — gains mutating/query methods (`addBlock`, `removeBlock`, `updateBlock`, `syncCalendarEvents`, `block(covering:)`) moved down from `DailyPlanManager`.
- `W8ASec/DailyPlan/Models/DailyPlanManager.swift` — becomes a thin persisting wrapper around those `DailyPlan` methods; gains `applyDraft(_:)`; loses `nextBlockStart(after:)` (dead once the gap-filler no longer needs it).
- `W8ASec/DailyPlan/Models/DailyPlanDraft.swift` (new) — the scratch, non-persisting, undoable draft.
- `W8ASec/DailyPlan/TimeBlockEditPopover.swift` (new) — replaces the private `TimeBlockEditSheet` in `TimeGridView.swift`.
- `W8ASec/DailyPlan/TimeGridView.swift` — edits `DailyPlanDraft` instead of `DailyPlanManager`; popover instead of sheet; "+" adds immediately.
- `W8ASec/DailyPlan/UnplacedReminderListView.swift`, `W8ASec/DailyPlan/DailyPlannerView.swift` — same swap to `DailyPlanDraft`; `DailyPlannerView` gains an `onCommit: () -> Void` callback and syncs calendar events into the draft.
- `W8ASec/DailyPlan/DailyPlanWindowController.swift` — owns a `DailyPlanDraft`, implements `windowShouldClose` discard-confirmation, gains `show(asChildOf:)` and `onClosed`.
- `W8ASec/DailyPlan/GapFillerOverlayView.swift` — collapses to a single "Open Planner" button; `GapFillerAddBlockSheet` removed.
- `W8ASec/DailyPlan/DailyPlanOverlayWindowController.swift` — `.gap` opens a child `DailyPlanWindowController` instead of mutating the live plan directly; drops `markFreeTime`/`freeTimeEnd`/`onPlanChanged` (now dead — the existing `planChangeSubscription` sink in `AppDelegate` already re-evaluates on any live-plan change).
- `W8ASec/BreakOverlay/FullScreenOverlayWindowController.swift` — exposes the currently-shown window so the overlay controller can parent a child window to it.
- `W8ASec/AppDelegate.swift` — drops the now-dead `overlayController.onPlanChanged` wiring.
- New tests: `W8ASecTests/DailyPlanTests.swift`, `W8ASecTests/DailyPlanDraftTests.swift`. Existing `DailyPlanManagerTests.swift` must keep passing unmodified (same public API, different implementation).

---

### Task 1: Move plan logic onto `DailyPlan`; add `applyDraft`

**Files:**
- Modify: `W8ASec/DailyPlan/Models/DailyPlan.swift`
- Modify: `W8ASec/DailyPlan/Models/DailyPlanManager.swift`
- Test: `W8ASecTests/DailyPlanTests.swift` (new)

**Interfaces:**
- Produces (on `DailyPlan`, used by Tasks 1-7):
  - `mutating func addBlock(_ block: TimeBlock)`
  - `mutating func removeBlock(id: UUID)`
  - `mutating func updateBlock(_ block: TimeBlock)`
  - `mutating func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore)`
  - `func block(covering date: Date) -> TimeBlock?`
- Produces (on `DailyPlanManager`, used by Task 2):
  - `func applyDraft(_ draftPlan: DailyPlan)`

- [ ] **Step 1: Write failing tests in `W8ASecTests/DailyPlanTests.swift`** covering, on a bare `DailyPlan` value (no manager involved):
  - `addBlock`/`removeBlock`/`updateBlock` mutate `blocks` as expected.
  - `block(covering:)` prefers a manual/reminder override (`sourceKind != .event`) over an overlapping event block, and within the same tier prefers `.blocking` over `.allowed` (port the two scenarios already covered in `DailyPlanManagerTests.blockCoveringPrefersBlockingOverOverlappingAllowed` plus one override-vs-event case, as a `DailyPlan`-level test).
  - `syncCalendarEvents` adds a new block for an unseen item and refreshes title/time (but not `mode`) for an existing matched block (port the scenarios from `DailyPlanManagerTests`/`CalendarDefaultModeStoreTests` as needed).

- [ ] **Step 2: Run the new tests, confirm they fail** (methods don't exist yet).

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanTests`
Expected: FAIL to build (unknown members).

- [ ] **Step 3: Implement the methods on `DailyPlan` in `DailyPlan.swift`**, moving the bodies verbatim from `DailyPlanManager.swift`'s `addBlock`/`removeBlock`/`updateBlock`/`block(covering:)`/the `syncCalendarEvents` extension (drop the `persist()` calls — `DailyPlan` has no persistence).

- [ ] **Step 4: Run the new tests, confirm they pass.**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanTests`
Expected: PASS

- [ ] **Step 5: Refactor `DailyPlanManager` to delegate to `DailyPlan`'s new methods**, e.g. `addBlock(_:)` becomes `plan.addBlock(block); persist()`. Leave `nextBlockStart(after:)` as-is for now — it's still called by `DailyPlanOverlayWindowController`'s gap-filler code until Task 7 removes that call site; Task 7 deletes `nextBlockStart(after:)` itself once its only caller is gone. Add `func applyDraft(_ draftPlan: DailyPlan) { plan.blocks = draftPlan.blocks; plan.committed = true; persist() }`.

- [ ] **Step 6: Run the full existing suite to confirm no regression.**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanManagerTests`
Expected: PASS, unchanged assertions.

- [ ] **Step 7: Commit.**

```bash
git add W8ASec/DailyPlan/Models/DailyPlan.swift W8ASec/DailyPlan/Models/DailyPlanManager.swift W8ASecTests/DailyPlanTests.swift
git commit -m "refactor: move plan mutation/query logic onto DailyPlan, add applyDraft"
```

---

### Task 2: `DailyPlanDraft` — scratch plan, `hasChanges`, stale-day guard

**Files:**
- Create: `W8ASec/DailyPlan/Models/DailyPlanDraft.swift`
- Test: `W8ASecTests/DailyPlanDraftTests.swift` (new)

**Interfaces:**
- Consumes: `DailyPlanManager.plan: DailyPlan` (read), `DailyPlanManager.applyDraft(_:)` (Task 1).
- Produces (used by Tasks 3-7):
  - `final class DailyPlanDraft: ObservableObject { @Published private(set) var plan: DailyPlan }`
  - `init(seedFrom manager: DailyPlanManager)`
  - `var hasChanges: Bool`
  - `func commit(into manager: DailyPlanManager)`
  - `func addBlock(_ block: TimeBlock)`
  - `func removeBlock(id: UUID)`
  - `func updateBlock(_ block: TimeBlock)`
  - `func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore)`

- [ ] **Step 1: Write failing tests in `W8ASecTests/DailyPlanDraftTests.swift`:**
  - `init(seedFrom:)` copies the manager's current plan; `hasChanges` is `false` immediately after.
  - `addBlock`/`removeBlock`/`updateBlock` mutate `draft.plan` but leave `manager.plan` untouched; `hasChanges` becomes `true`.
  - `syncCalendarEvents` merges into `draft.plan` only, `manager.plan` untouched.
  - `commit(into:)` writes `draft.plan.blocks` into the manager, sets `manager.plan.committed == true`, and afterward `draft.hasChanges == false`.
  - `commit(into:)` is a no-op (manager unchanged) when `manager.plan.date` is not the same calendar day as the draft's seeded date (stale-draft guard — this is the Review Focus item on day rollover).

- [ ] **Step 2: Run tests, confirm they fail.**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanDraftTests`
Expected: FAIL to build.

- [ ] **Step 3: Implement `DailyPlanDraft`** in `DailyPlanDraft.swift`:

```swift
final class DailyPlanDraft: ObservableObject {
    @Published private(set) var plan: DailyPlan
    private var seededPlan: DailyPlan

    init(seedFrom manager: DailyPlanManager) {
        plan = manager.plan
        seededPlan = manager.plan
    }

    var hasChanges: Bool { plan != seededPlan }

    func commit(into manager: DailyPlanManager) {
        guard Calendar.current.isDate(plan.date, inSameDayAs: manager.plan.date) else { return }
        manager.applyDraft(plan)
        // Re-sync both to the now-live state so `hasChanges` reads false right after a
        // successful commit — without this, `plan` still differs from the pre-edit
        // `seededPlan` and a just-committed draft would incorrectly still report changes.
        plan = manager.plan
        seededPlan = manager.plan
    }

    func addBlock(_ block: TimeBlock) { plan.addBlock(block) }
    func removeBlock(id: UUID) { plan.removeBlock(id: id) }
    func updateBlock(_ block: TimeBlock) { plan.updateBlock(block) }
    func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore) {
        plan.syncCalendarEvents(items, defaultModeStore: defaultModeStore)
    }
}
```

- [ ] **Step 4: Run tests, confirm they pass.**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanDraftTests`
Expected: PASS

- [ ] **Step 5: Commit.**

```bash
git add W8ASec/DailyPlan/Models/DailyPlanDraft.swift W8ASecTests/DailyPlanDraftTests.swift
git commit -m "feat: add DailyPlanDraft, a scratch copy of the plan with blind-swap commit"
```

---

### Task 3: Undo/redo on `DailyPlanDraft`

**Files:**
- Modify: `W8ASec/DailyPlan/Models/DailyPlanDraft.swift`
- Test: `W8ASecTests/DailyPlanDraftTests.swift`

**Interfaces:**
- Produces (used by Tasks 5-7): every mutation method above gains an `undoManager: UndoManager?` parameter:
  - `func setPlanUndoably(_ newPlan: DailyPlan, undoManager: UndoManager?)`
  - `func addBlock(_ block: TimeBlock, undoManager: UndoManager?)`
  - `func removeBlock(id: UUID, undoManager: UndoManager?)`
  - `func updateBlock(_ block: TimeBlock, undoManager: UndoManager?)` (kept for discrete single-field-free updates; Task 5's popover uses `setPlanUndoably` directly for its session-close commit — see Task 5)
  - `syncCalendarEvents` keeps its Task-2 signature, no `undoManager` — automatic sync is not a user edit and must not be undoable (it runs once, before any edits, so the stack should start clean).

- [ ] **Step 1: Write failing tests:**
  - `addBlock(_:undoManager:)` followed by `undoManager.undo()` restores the prior `plan` (block gone); a subsequent `undoManager.redo()` re-adds it.
  - `removeBlock(id:undoManager:)` round-trips the same way.
  - Compound sequence (the Review Focus item): `addBlock(A, undoManager:)`, then `setPlanUndoably(planWithAEdited, undoManager:)` (simulating a popover session editing the just-added block), then two `undo()` calls restore the plan from before `A` was added; two `redo()` calls replay both steps.
  - A call that doesn't actually change the plan (e.g. `updateBlock` with an identical block) registers no undo action (`undoManager.canUndo == false` immediately after, starting from a fresh `UndoManager`).

- [ ] **Step 2: Run tests, confirm they fail.**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanDraftTests`
Expected: FAIL (no `undoManager:` parameter yet).

- [ ] **Step 3: Implement `setPlanUndoably` and thread it through the mutation methods.** This is the one piece of non-obvious algorithm in this plan — implement it exactly as follows (the recursive registration is what makes undo and redo symmetric without separate redo bookkeeping):

```swift
func setPlanUndoably(_ newPlan: DailyPlan, undoManager: UndoManager?) {
    guard newPlan != plan else { return }
    let previous = plan
    plan = newPlan
    undoManager?.registerUndo(withTarget: self) { target in
        target.setPlanUndoably(previous, undoManager: undoManager)
    }
}

func addBlock(_ block: TimeBlock, undoManager: UndoManager?) {
    var updated = plan
    updated.addBlock(block)
    setPlanUndoably(updated, undoManager: undoManager)
}
// removeBlock / updateBlock follow the same shape: copy `plan`, mutate the copy with the
// Task-1 `DailyPlan` method, pass the copy to `setPlanUndoably`.
```

- [ ] **Step 4: Run tests, confirm they pass.**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanDraftTests`
Expected: PASS

- [ ] **Step 5: Commit.**

```bash
git add W8ASec/DailyPlan/Models/DailyPlanDraft.swift W8ASecTests/DailyPlanDraftTests.swift
git commit -m "feat: add symmetric undo/redo to DailyPlanDraft mutations"
```

---

### Task 4: Wire `DailyPlannerView` / `TimeGridView` / `UnplacedReminderListView` to `DailyPlanDraft`

**Files:**
- Modify: `W8ASec/DailyPlan/DailyPlannerView.swift`
- Modify: `W8ASec/DailyPlan/TimeGridView.swift` (drop target and `+` button only in this task — popover is Task 5)
- Modify: `W8ASec/DailyPlan/UnplacedReminderListView.swift`
- Modify: `W8ASec/DailyPlan/DailyPlanWindowController.swift` (call-site fix only — see Step 4; Task 6 upgrades this file further)
- Modify: `W8ASec/DailyPlan/DailyPlanOverlayWindowController.swift` (call-site fix only, `.unplannedDay` case — see Step 5; Task 7 touches this file again for the unrelated `.gap` case)

**Interfaces:**
- Consumes: `DailyPlanDraft` (Tasks 2-3).
- Produces (used by Tasks 6-7): `DailyPlannerView(draft: DailyPlanDraft, calendarProviderFactory: CalendarProviderFactory, reminderProvider: ReminderProvider = EventKitReminderProvider(), defaultModeStore: CalendarDefaultModeStore = CalendarDefaultModeStore(), onCommit: @escaping () -> Void)`. `DailyPlannerView` itself never touches `DailyPlanManager` — the "Commit Plan" button only ever calls `onCommit()`; every caller's `onCommit` closure is responsible for calling `draft.commit(into: manager)` itself. This keeps `DailyPlannerView` ignorant of which manager it's committing into, which matters because its two hosts (Task 6's window controller, and the overlay's `.unplannedDay` case fixed in Step 5 below) have different follow-up behavior after commit.

- [ ] **Step 1: Replace `@ObservedObject var planManager: DailyPlanManager` with `@ObservedObject var draft: DailyPlanDraft` in all three views**, and `let defaultModeStore`/`let reminderProvider` params unchanged. In `TimeGridView`, replace every `planManager.plan`/`planManager.addBlock(...)` with `draft.plan`/`draft.addBlock(..., undoManager: undoManager)`, reading `undoManager` from `@Environment(\.undoManager) private var undoManager`. Same for the drop destination's `planManager.addBlock(block)` call. (The `+` button and the edit sheet itself move to Task 5 — for this task it's fine if the `+` button still opens the old sheet against `draft` instead of `planManager`, as a mechanical rename, since Task 5 replaces that sheet wholesale.)
- [ ] **Step 2: In `UnplacedReminderListView`, replace `planManager` references with `draft`** (`placedIdentifiers` reads `draft.plan.blocks`).
- [ ] **Step 3: In `DailyPlannerView`, replace the `planManager` property with `draft: DailyPlanDraft`, add `let onCommit: () -> Void`**, change `syncCalendarEvents()` to call `draft.syncCalendarEvents(events, defaultModeStore: defaultModeStore)`, and change the "Commit Plan" button's action to just `onCommit()` (per the Interfaces note above — `DailyPlannerView` does not call `draft.commit` itself).
- [ ] **Step 4: Fix `DailyPlanWindowController.show()`'s now-broken call site** (it still passes the old `DailyPlannerView(planManager:calendarProviderFactory:)` signature). Replace it with:
  ```swift
  let draft = DailyPlanDraft(seedFrom: planManager)
  let plannerView = DailyPlannerView(
      draft: draft,
      calendarProviderFactory: calendarProviderFactory,
      onCommit: { draft.commit(into: self.planManager) }
  )
  ```
  This is intentionally minimal — no discard-confirmation yet, the draft is a local rather than stored on `self`, and nothing closes the window after commit. Task 6 replaces this whole block with the real version (stored draft, `windowShouldClose`, close-on-commit). Don't build out Task 6's behavior here.
- [ ] **Step 5: Fix `DailyPlanOverlayWindowController.makeContentView(for:)`'s `.unplannedDay` case the same way — this is its final form, nothing upgrades it later except Task 7's unrelated undo-manager-environment addition:**
  ```swift
  case .unplannedDay:
      let draft = DailyPlanDraft(seedFrom: planManager)
      DailyPlannerView(
          draft: draft,
          calendarProviderFactory: calendarProviderFactory,
          onCommit: { [weak self] in
              guard let self else { return }
              draft.commit(into: self.planManager)
          }
      )
  ```
  No window to close here — per the spec, this overlay has no chrome and committing is its only exit; the existing `AppDelegate.planChangeSubscription` (on `planManager.$plan`) already re-evaluates the scheduler once `commit(into:)` writes to `planManager`, which is what makes the overlay transition away from `.unplannedDay` on its own.
- [ ] **Step 6: Update `TimeBlockEditSheet`'s call sites inside `TimeGridView`** to call `draft.addBlock`/`draft.updateBlock`/`draft.removeBlock`, passing `undoManager: undoManager` (the same environment value Step 1 reads) to each — these methods have no default for that parameter, so every call site must supply it even though Task 5 deletes this whole sheet and its call sites shortly after.
- [ ] **Step 7: Build the project to confirm it compiles.** (No new tests here — this task is a mechanical rewire; Task 1-3's tests already cover the underlying logic, and Task 8 covers the integrated behavior end-to-end.)

Run: `xcodebuild build -scheme W8ASec -destination 'platform=macOS'`
Expected: BUILD SUCCEEDED

- [ ] **Step 8: Commit.**

```bash
git add W8ASec/DailyPlan/DailyPlannerView.swift W8ASec/DailyPlan/TimeGridView.swift W8ASec/DailyPlan/UnplacedReminderListView.swift W8ASec/DailyPlan/DailyPlanWindowController.swift W8ASec/DailyPlan/DailyPlanOverlayWindowController.swift
git commit -m "refactor: planner views edit a DailyPlanDraft instead of the live DailyPlanManager"
```

---

### Task 5: Popover block editor with session-scoped undo

**Files:**
- Create: `W8ASec/DailyPlan/TimeBlockEditPopover.swift`
- Modify: `W8ASec/DailyPlan/TimeGridView.swift`

**Interfaces:**
- Consumes: `DailyPlanDraft.setPlanUndoably`/`addBlock`/`removeBlock` (Task 3), `@Environment(\.undoManager)`.
- Produces: no new public interface outside this file — `TimeBlockEditPopover` is private to `TimeGridView`'s module.

Decided mechanics (locking this down so the implementer isn't guessing): live field edits inside the popover (every keystroke in the title field, every `DatePicker`/`Picker` change) must **not** each register a separate undo step — that would make Cmd+Z undo one keystroke at a time, which is useless. Instead: on opening the popover, snapshot `draft.plan` into local `@State private var sessionBaseline: DailyPlan` and copy the block being edited into local `@State private var editedBlock: TimeBlock`; the popover's fields bind to `editedBlock` directly (no draft/undo involvement while typing); the grid substitutes `editedBlock` for its real block when rendering so edits are visible live; on popover dismissal, fold the one net change into the draft as a single undo step via `draft.setPlanUndoably(planWithEditedBlockApplied, undoManager: undoManager)`.

- [ ] **Step 1: In `TimeGridView`, replace `@State private var editingBlock: TimeBlock?` with:**
  ```swift
  @Environment(\.undoManager) private var undoManager
  @State private var editingBlockID: UUID?
  @State private var editedBlock: TimeBlock?
  @State private var sessionBaseline: DailyPlan?
  ```
- [ ] **Step 2: Add a helper that resolves what to render for a given stored block:**
  ```swift
  private func displayBlock(for block: TimeBlock) -> TimeBlock {
      block.id == editingBlockID ? (editedBlock ?? block) : block
  }
  ```
  Update `blockRectangle(for:)`'s body to render `displayBlock(for: block)`'s `title`/times/`mode` instead of `block`'s directly (positions/heights still come from the real stored `block.startTime`/`endTime` unless you choose to live-reposition from `editedBlock` too — either is acceptable, live-repositioning matches Apple Calendar's behavior and is the better experience if it's no more code).
- [ ] **Step 3: Write `startEditing(_ block: TimeBlock)` and `closeEditSession()` in `TimeGridView`:**
  ```swift
  private func startEditing(_ block: TimeBlock) {
      sessionBaseline = draft.plan
      editedBlock = block
      editingBlockID = block.id
  }

  private func closeEditSession() {
      defer { editingBlockID = nil; editedBlock = nil; sessionBaseline = nil }
      guard let editedBlock, let sessionBaseline else { return }
      var updated = sessionBaseline
      updated.updateBlock(editedBlock)
      draft.setPlanUndoably(updated, undoManager: undoManager)
  }
  ```
- [ ] **Step 4: Replace the `+` button's action** with: create the new block value (same literal as today — title "Free Time", `mode: .allowed`, now/+1hr), call `draft.addBlock(newBlock, undoManager: undoManager)` immediately (this is its own undo step, matching "Google Calendar: create event, it's applied"), then `startEditing(newBlock)` to open the popover on it.
- [ ] **Step 5: Change `blockRectangle(for:)`'s `Button` action from `editingBlock = block` to `startEditing(block)`**, and attach the popover:
  ```swift
  .popover(isPresented: Binding(
      get: { editingBlockID == block.id },
      set: { isPresented in if !isPresented { closeEditSession() } }
  )) {
      if let editedBlock, editingBlockID == block.id {
          TimeBlockEditPopover(
              block: Binding(get: { editedBlock }, set: { self.editedBlock = $0 }),
              onDelete: {
                  draft.removeBlock(id: block.id, undoManager: undoManager)
                  editingBlockID = nil; editedBlock = nil; sessionBaseline = nil
              }
          )
      }
  }
  ```
- [ ] **Step 6: Delete the private `TimeBlockEditSheet` struct and the `.sheet(item: $editingBlock)` modifier from `TimeGridView.swift`.**
- [ ] **Step 7: Create `TimeBlockEditPopover` in `TimeBlockEditPopover.swift`:**
  ```swift
  struct TimeBlockEditPopover: View {
      @Binding var block: TimeBlock
      let onDelete: () -> Void

      var body: some View {
          VStack(alignment: .leading, spacing: 12) {
              TextField("Title", text: $block.title)
              DatePicker("Start", selection: $block.startTime, displayedComponents: [.hourAndMinute])
              DatePicker("End", selection: $block.endTime, displayedComponents: [.hourAndMinute])
              Picker("Mode", selection: $block.mode) {
                  Text("Blocking").tag(TimeBlock.Mode.blocking)
                  Text("Allowed").tag(TimeBlock.Mode.allowed)
              }
              .pickerStyle(.segmented)
              Divider()
              Button("Delete", role: .destructive, action: onDelete)
          }
          .padding()
          .frame(minWidth: 280)
      }
  }
  ```
- [ ] **Step 8: Build and manually verify in the running app** (no automated UI test for popover interaction in this codebase's existing suite; Task 8 covers this as part of end-to-end verification) — note here, don't re-verify yet: tap a block, edit its title, dismiss by clicking elsewhere, Cmd+Z restores the old title; tap "+", immediately Cmd+Z, the new block disappears.
- [ ] **Step 9: Commit.**

```bash
git add W8ASec/DailyPlan/TimeBlockEditPopover.swift W8ASec/DailyPlan/TimeGridView.swift
git commit -m "feat: replace block-edit sheet with a live-editing popover, session-scoped undo"
```

---

### Task 6: `DailyPlanWindowController` owns the draft, discard-confirmation, reusable as a child window

**Files:**
- Modify: `W8ASec/DailyPlan/DailyPlanWindowController.swift`

**Interfaces:**
- Consumes: `DailyPlanDraft` (Task 2), `DailyPlannerView(draft:calendarProviderFactory:reminderProvider:defaultModeStore:onCommit:)` (Task 4) — `DailyPlannerView` itself is unchanged by this task.
- Produces (used by Task 7):
  - `init(planManager: DailyPlanManager, calendarProviderFactory: CalendarProviderFactory, onClosed: (() -> Void)? = nil)`
  - `func show(asChildOf parent: NSWindow? = nil)` (replaces `show()`; existing no-arg call sites keep compiling via the default)

This task upgrades Task 4 Step 4's minimal `show()` body (a local, un-stored draft; no discard-confirmation; nothing closes the window after commit) to the real version.

- [ ] **Step 1: Add `onClosed: (() -> Void)?` and store the draft on `self`.** Add `private var draft: DailyPlanDraft?`. In `show(asChildOf parent: NSWindow? = nil)`, replace Task 4 Step 4's local `let draft = DailyPlanDraft(seedFrom: planManager)` with `self.draft = DailyPlanDraft(seedFrom: planManager)`, and change the `onCommit` closure passed to `DailyPlannerView` to `{ [weak self] in guard let self else { return }; self.draft?.commit(into: self.planManager); self.window?.close() }`. Keep the existing window construction (title "Edit Today's Plan", styleMask, frame) unchanged.
- [ ] **Step 2: After `makeKeyAndOrderFront`, if `parent` is non-nil, call `parent.addChildWindow(window, ordered: .above)`.**
- [ ] **Step 3: Implement `windowShouldClose(_:) -> Bool` in the `NSWindowDelegate` extension:**
  ```swift
  func windowShouldClose(_ sender: NSWindow) -> Bool {
      guard let draft, draft.hasChanges else { return true }
      let alert = NSAlert()
      alert.messageText = "Do you want to save the changes you made?"
      alert.addButton(withTitle: "Save")
      alert.addButton(withTitle: "Don't Save")
      alert.addButton(withTitle: "Cancel")
      switch alert.runModal() {
      case .alertFirstButtonReturn: draft.commit(into: planManager); return true
      case .alertSecondButtonReturn: return true
      default: return false
      }
  }
  ```
- [ ] **Step 4: In `windowWillClose`, before nilling `window`, detach from any parent and clear the draft:** `window?.parent?.removeChildWindow(window!)`, then `draft = nil`, then `onClosed?()`, then existing `window = nil`.
- [ ] **Step 5: Build.**

Run: `xcodebuild build -scheme W8ASec -destination 'platform=macOS'`
Expected: BUILD SUCCEEDED

- [ ] **Step 6: Manually verify (per Review Focus):** open "Edit Today's Plan" from the menu bar, close it with no edits (no alert), reopen, make an edit, close via the red button (Save/Don't Save/Cancel alert appears), choose each option once and confirm the live plan does/doesn't reflect the edit accordingly.
- [ ] **Step 7: Commit.**

```bash
git add W8ASec/DailyPlan/DailyPlanWindowController.swift
git commit -m "feat: DailyPlanWindowController owns the draft and confirms discard on close"
```

---

### Task 7: "Open Planner" replaces the gap-filler's quick actions, as a child window of the overlay

**Files:**
- Modify: `W8ASec/DailyPlan/GapFillerOverlayView.swift`
- Modify: `W8ASec/DailyPlan/DailyPlanOverlayWindowController.swift`
- Modify: `W8ASec/BreakOverlay/FullScreenOverlayWindowController.swift`
- Modify: `W8ASec/AppDelegate.swift`
- Modify: `W8ASec/DailyPlan/Models/DailyPlanManager.swift` (final removal of `nextBlockStart(after:)` — see Step 6)

**Interfaces:**
- Consumes: `DailyPlanWindowController.show(asChildOf:)`/`onClosed` (Task 6).
- Produces: `FullScreenOverlayWindowController.currentWindow: NSWindow?` (read-only accessor for the window it's currently showing, or `nil`).

- [ ] **Step 1: In `FullScreenOverlayWindowController`, add `var currentWindow: NSWindow? { window }`.**
- [ ] **Step 2: Rewrite `GapFillerOverlayView`** to a single property `let onOpenPlanner: () -> Void` and one button:
  ```swift
  struct GapFillerOverlayView: View {
      let onOpenPlanner: () -> Void

      var body: some View {
          VStack(spacing: 28) {
              Text("Nothing planned right now")
                  .font(.system(size: 32, weight: .semibold))
                  .foregroundStyle(.white)
              Button("Open Planner", action: onOpenPlanner)
                  .buttonStyle(.borderedProminent)
                  .controlSize(.large)
          }
          .padding(40)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Color.black)
      }
  }
  ```
  Delete the private `GapFillerAddBlockSheet` struct entirely.
- [ ] **Step 3: In `DailyPlanOverlayWindowController`, add `private var gapPlannerController: DailyPlanWindowController?` and `private func openPlannerForGap()`:**
  ```swift
  private func openPlannerForGap() {
      let controller = DailyPlanWindowController(
          planManager: planManager,
          calendarProviderFactory: calendarProviderFactory,
          onClosed: { [weak self] in self?.gapPlannerController = nil }
      )
      gapPlannerController = controller
      controller.show(asChildOf: overlay.currentWindow)
  }
  ```
- [ ] **Step 4: In `makeContentView(for:)`'s `.gap` case, replace the `GapFillerOverlayView(...)` construction** with `GapFillerOverlayView(onOpenPlanner: { [weak self] in self?.openPlannerForGap() })`.
- [ ] **Step 5: Guarantee `@Environment(\.undoManager)` is non-nil for the `.unplannedDay` case**, which is the one remaining place `DailyPlannerView` is hosted directly inside the borderless overlay window rather than an ordinary `NSWindow` (the spec flags this window type as the one that may not vend a default `UndoManager`). Task 4 Step 5 already built this case's `DailyPlannerView(...)` call — just wrap its result: `DailyPlannerView(...).environment(\.undoManager, UndoManager())`. Constructing one explicitly removes the risk rather than discovering it at Task 8's manual pass.
- [ ] **Step 6: Delete `markFreeTime()`, `freeTimeEnd(from:)`, and the `onPlanChanged: (() -> Void)?` property from `DailyPlanOverlayWindowController`** — all now dead (nothing calls `onPlanChanged` anymore; `AppDelegate`'s `planChangeSubscription` on `planManager.$plan` already re-evaluates the scheduler after `applyDraft` fires it). `freeTimeEnd(from:)` was `nextBlockStart(after:)`'s only caller (added back in Task 1) — now delete `DailyPlanManager.nextBlockStart(after:)` too, in `DailyPlanManager.swift`.
- [ ] **Step 7: In `AppDelegate.setupDailyPlan()`, delete the `overlayController.onPlanChanged = { ... }` block** (Step 6 removed the property it assigns to).
- [ ] **Step 8: Build.**

Run: `xcodebuild build -scheme W8ASec -destination 'platform=macOS'`
Expected: BUILD SUCCEEDED

- [ ] **Step 9: Manually verify (per Review Focus):** force a `.gap` status (e.g. commit an empty plan for "now"), confirm the overlay shows "Open Planner" only; click it, confirm an ordinary titled window opens on top of the still-visible full-screen overlay; close it with "Don't Save", confirm the overlay is still intact and clicking "Open Planner" again works cleanly a second time.
- [ ] **Step 10: Commit.**

```bash
git add W8ASec/DailyPlan/GapFillerOverlayView.swift W8ASec/DailyPlan/DailyPlanOverlayWindowController.swift W8ASec/BreakOverlay/FullScreenOverlayWindowController.swift W8ASec/AppDelegate.swift W8ASec/DailyPlan/Models/DailyPlanManager.swift
git commit -m "feat: gap-filler opens the real planner as a child window instead of writing to the live plan"
```

---

### Task 8: End-to-end verification

**Files:** none (verification only).

- [ ] **Step 1: Run the full test suite.**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS'`
Expected: all tests PASS, including Tasks 1-3's new files and the untouched `DailyPlanManagerTests`/`DailyPlanSchedulerTests`/`TimeBlockFactoryTests`/`CalendarDefaultModeStoreTests`.

- [ ] **Step 2: Build Release and run the actual app** (per the `run` skill: launch the real built app, not just the test suite), covering the full path this plan was written for:
  - First-plan flow (`.unplannedDay`): the full-screen overlay shows `DailyPlannerView`; drag a reminder onto the grid, add a block via `+`, edit a block's mode in the popover, Cmd+Z one of those edits — confirm nothing shields the screen and the live `dailyPlan.json` is untouched until "Commit Plan"; click it, confirm the overlay disappears.
  - Gap flow (`.gap`): confirm "Open Planner" opens the ordinary window above the still-visible overlay, edits there are also draft-scoped, and committing resolves the gap (status flips once the committed plan now covers "now").
  - "Edit Today's Plan" on an already-committed day: open it, make no changes, close — no alert; make a change, close via the window's close button — Save/Don't Save/Cancel alert appears and each choice behaves as expected.
- [ ] **Step 3: Report results.** If anything in this pass doesn't match the spec or this plan, stop and surface it rather than patching silently — per `superpowers:verification-before-completion`, evidence (what was actually seen running) goes in the report, not an assumption that it works.

---

## Self-Review

**Spec coverage:** Session-scoped drafting (Tasks 2-4, 6), mistake recovery via live-apply + Cmd+Z inside the block editor (Task 3, 5), popover replacing the sheet with Delete separated from other controls (Task 5), discard-confirmation on close (Task 6), mode naming (already shipped, untouched by this plan), calendar-sync-into-draft (Task 4 Step 3), commit-as-blind-swap with the stale-day guard (Task 2), "Open Planner" replacing both gap-filler quick actions as a child window (Task 7) — every Decided-design bullet in the spec maps to a task above.

**Step scan:** Checked each step for either a decided signature/value or a verification command; Task 5 and 6 carry full code bodies because they encode the one non-obvious mechanic each (session-buffered live edits; the alert's three-way branch) that the spec leaves the implementer no way to derive from a signature alone.

**Type consistency:** `DailyPlanDraft`'s method names (`addBlock`/`removeBlock`/`updateBlock`/`syncCalendarEvents`/`commit`/`setPlanUndoably`) are used identically across Tasks 2-7; `DailyPlannerView(draft:calendarProviderFactory:reminderProvider:defaultModeStore:onCommit:)`'s signature introduced in Task 4 is the one Task 6 calls.

**Review Focus coverage:** all five items have an explicit test or manual-verification step (closing-with-no-changes in Task 6 Step 7; stale-day guard in Task 2 Step 1; undo/redo compound sequence in Task 3 Step 1; drag-writes-draft-only folded into Task 4 (covered structurally — `TimeGridView`'s drop destination only ever sees `draft`, there is no code path left that reaches `planManager`) and exercised manually in Task 8 Step 2; calendar-sync-into-draft in Task 8 Step 2's first bullet, building on Task 1's port of the existing sync-merge test).

**Proportion:** eight tasks for an eleven-bullet Decided design plus the two open questions it resolves is proportionate; most code blocks above are either the one genuinely non-obvious algorithm (Task 3's `setPlanUndoably`, Task 5's session-close fold) or short enough that writing the signature alone would've left real ambiguity (the alert's button-to-action mapping in Task 6).
