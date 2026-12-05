# Daily Time Planning Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a daily time-planning feature that blocks the screen from midnight until the user builds and commits a plan for the day — today's grid auto-populated from a chosen calendar provider (Apple Calendar or Google Calendar) plus Apple Reminders dragged in — enforces that plan for the rest of the day, and lets the user edit it anytime from the menu bar.

**Architecture:** New `DailyPlan/` feature module (models, calendar/reminder providers, scheduler, planner UI, overlay presentations) plus a mechanical extraction of `BreakOverlayWindowController`'s window-lifecycle code into a shared `Overlay/FullScreenOverlayWindowController` that both the existing break overlay and the new daily-plan overlay use.

**Tech Stack:** Swift, SwiftUI, AppKit (`NSWindow`/`NSHostingView`), EventKit, `ASWebAuthenticationSession` + Keychain + URLSession (Google OAuth/Calendar API v3), Swift Testing (`@Test`/`#expect`, not XCTest — matches `W8ASecTests/W8ASecTests.swift`), `@AppStorage`/`UserDefaults`, JSON file persistence via `FileManager`.

**Spec:** `/Users/hananiah/.claude/plans/make-a-plan-and-polymorphic-acorn.md`

## Global Constraints

- App Sandbox must remain enabled (`com.apple.security.app-sandbox`) — the app is Mac App Store distributed.
- Do not modify the Cmd+Q/Cmd+Tab/Force Quit bypass behavior of the overlay mechanism — explicitly out of scope.
- Do not attempt multi-monitor overlay coverage — overlays remain `NSScreen.main`-only, matching existing behavior.
- Only one calendar provider is active at a time (Apple Calendar or Google Calendar, user's choice in Settings) — never merged. Reminders/tasks are always Apple Reminders (EventKit) — no other task-app provider.
- Calendar events are synced into the grid automatically (never dragged); only Reminders are drag sources.
- No history retention: only today's `DailyPlan` persists; a stale stored date is discarded and replaced with a fresh, uncommitted plan.
- No in-grid drag-to-resize/reposition of existing blocks in v1 — editing an existing block is via an edit sheet (title/start/end/mode), not a second drag gesture.
- Per-calendar default mode falls back to `.blocking` when unset (course-schedule-style calendars are the explicit opt-out case, set by the user); once a user overrides a synced block's mode, re-syncing must not silently reset it back to the calendar default.
- Committing a plan is always allowed regardless of day coverage — no full-day-coverage requirement blocks `commit()`.
- Deployment target is macOS 26.5 (confirmed via `project.pbxproj`) — use `EKEventStore.requestFullAccessToEvents()`/`requestFullAccessToReminders()` directly; no pre-macOS-14 API branching is needed.
- Google OAuth client credentials are supplied by the user (their own Google Cloud project) — nothing in this plan creates Google-side credentials.
- Test command: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests` (confirmed working against the existing `W8ASecTests` target, which uses Swift Testing).
- Model selection for every dispatched subagent follows the executing skill's tiering (cheap model for mechanical/well-specified tasks, standard for multi-file integration, most capable for architecture/judgment-heavy tasks and the final whole-branch review) — Tasks 6 (Google OAuth) and 8 (overlay extraction) are judgment-heavy and should use the most capable available model for both implementer and reviewer.

## Review Focus

- A calendar/reminder item with no explicit time (an all-day event, or a reminder with no due date) is synced/dropped onto the grid — it must become a valid `TimeBlock`, not crash on a nil unwrap. (Task 10)
- The scheduler's periodic tick crosses local midnight while the app keeps running — the stale plan must roll over to a fresh, uncommitted plan for the new date without requiring a relaunch. (Task 3)
- Two blocks end up with overlapping time ranges — `block(covering:)` must deterministically resolve this (blocking wins over allowed/freeTime), not depend on array order. (Task 2)
- Calendar/Reminders access is denied, or the Google token is expired/revoked, when a fetch is attempted — providers must fail with a defined error rather than crash, so the UI can show an empty/error/reconnect state. (Task 5/6)
- The user commits a plan with zero blocks in it (Task 2), or re-syncs calendar events after manually overriding one synced block's mode (Task 10) — `commit()` must still set `committed = true`, and re-sync must preserve the user's override rather than resetting it to the calendar default.

---

## File Structure

New files:
- `W8ASec/DailyPlan/Models/TimeBlock.swift`
- `W8ASec/DailyPlan/Models/DailyPlan.swift`
- `W8ASec/DailyPlan/Models/DailyPlanStore.swift`
- `W8ASec/DailyPlan/Models/DailyPlanManager.swift`
- `W8ASec/Scheduling/DailyPlanScheduler.swift`
- `W8ASec/DailyPlan/CalendarDefaultModeStore.swift`
- `W8ASec/DailyPlan/Providers/ScheduleItem.swift`
- `W8ASec/DailyPlan/Providers/CalendarProvider.swift`
- `W8ASec/DailyPlan/Providers/ReminderProvider.swift`
- `W8ASec/DailyPlan/Providers/EventKitCalendarProvider.swift`
- `W8ASec/DailyPlan/Providers/EventKitReminderProvider.swift`
- `W8ASec/DailyPlan/Providers/GoogleOAuthClient.swift`
- `W8ASec/DailyPlan/Providers/KeychainTokenStore.swift`
- `W8ASec/DailyPlan/Providers/GoogleCalendarProvider.swift`
- `W8ASec/DailyPlan/Providers/CalendarProviderFactory.swift`
- `W8ASec/Overlay/FullScreenOverlayWindowController.swift`
- `W8ASec/DailyPlan/TimeGridMath.swift`
- `W8ASec/DailyPlan/DailyPlanOverlayWindowController.swift`
- `W8ASec/DailyPlan/BlockDetailOverlayView.swift`
- `W8ASec/DailyPlan/GapFillerOverlayView.swift`
- `W8ASec/DailyPlan/TimeBlockFactory.swift`
- `W8ASec/DailyPlan/ScheduleItemTransfer.swift`
- `W8ASec/DailyPlan/TimeGridView.swift`
- `W8ASec/DailyPlan/UnplacedReminderListView.swift`
- `W8ASec/DailyPlan/DailyPlannerView.swift`
- `W8ASec/Settings/CalendarProviderSettingsView.swift`
- `W8ASec/DailyPlan/DailyPlanWindowController.swift`

Modified files:
- `W8ASec/BreakOverlay/BreakOverlayWindowController.swift` (delegate lifecycle to the new shared base)
- `W8ASec/Settings/SettingsView.swift` (add Daily Plan section/link)
- `W8ASec/W8ASecApp.swift` (add "Edit Today's Plan" menu button)
- `W8ASec/AppDelegate.swift` (wire up the new manager/scheduler/controllers)
- `W8ASec.xcodeproj` signing & capabilities (Calendars/Reminders/network-client entitlements, usage strings, OAuth URL scheme)

---

### Task 1: Data model & persistence

**Files:**
- Create: `W8ASec/DailyPlan/Models/TimeBlock.swift`
- Create: `W8ASec/DailyPlan/Models/DailyPlan.swift`
- Create: `W8ASec/DailyPlan/Models/DailyPlanStore.swift`
- Test: `W8ASecTests/DailyPlanStoreTests.swift`

**Interfaces:**
- Produces:
  ```swift
  struct TimeBlock: Codable, Identifiable, Equatable {
      enum Mode: String, Codable { case blocking, allowed, freeTime }
      enum SourceKind: String, Codable { case event, reminder, none }
      var id: UUID
      var title: String
      var startTime: Date
      var endTime: Date
      var mode: Mode
      var sourceItemIdentifier: String?
      var sourceKind: SourceKind
      var sourceCalendarIdentifier: String?
  }

  struct DailyPlan: Codable, Equatable {
      var date: Date   // normalized to start-of-day, Calendar.current
      var blocks: [TimeBlock]
      var committed: Bool

      static func empty(for date: Date = Date()) -> DailyPlan
  }

  struct DailyPlanStore {
      static let defaultFileURL: URL   // Application Support/W8ASec/dailyPlan.json
      func load(from url: URL = DailyPlanStore.defaultFileURL) -> DailyPlan
      func save(_ plan: DailyPlan, to url: URL = DailyPlanStore.defaultFileURL) throws
  }
  ```

- [ ] **Step 1: Write failing tests for `DailyPlan.empty` and round-trip persistence**

```swift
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
```

- [ ] **Step 2: Run tests, confirm they fail** (types don't exist yet)

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanStoreTests`
Expected: FAIL to build — `TimeBlock`/`DailyPlan`/`DailyPlanStore` undefined.

- [ ] **Step 3: Implement `TimeBlock`, `DailyPlan`, `DailyPlanStore`**

`DailyPlan.date` is normalized with `Calendar.current.startOfDay(for:)`. `DailyPlanStore.load` reads the file at `url`; if missing, unreadable, or the decoded plan's `date` is not `Calendar.current.isDateInToday`, returns `DailyPlan.empty(for: Date())`. `save` creates the parent directory if needed and writes atomically (`Data.write(options: .atomic)`).

- [ ] **Step 4: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanStoreTests`
Expected: PASS (4 tests)

- [ ] **Step 5: Commit**

```bash
git add W8ASec/DailyPlan/Models W8ASecTests/DailyPlanStoreTests.swift
git commit -m "feat: add DailyPlan data model and JSON-file persistence"
```

---

### Task 2: DailyPlanManager

**Files:**
- Create: `W8ASec/DailyPlan/Models/DailyPlanManager.swift`
- Test: `W8ASecTests/DailyPlanManagerTests.swift`

**Interfaces:**
- Consumes: `TimeBlock`, `DailyPlan`, `DailyPlanStore` (Task 1)
- Produces:
  ```swift
  final class DailyPlanManager: ObservableObject {
      @Published private(set) var plan: DailyPlan
      init(store: DailyPlanStore = DailyPlanStore(), fileURL: URL = DailyPlanStore.defaultFileURL)
      func addBlock(_ block: TimeBlock)
      func removeBlock(id: UUID)
      func updateBlock(_ block: TimeBlock)
      func commit()
      func reloadIfNewDay(now: Date = Date())
      func block(covering date: Date) -> TimeBlock?
  }
  ```
  `syncCalendarEvents(_:defaultModeStore:)` is added to this class later, in Task 10, once `ScheduleItem` (Task 5) and `CalendarDefaultModeStore` (Task 4) exist — adding it here would reference types that don't exist yet at this point in the build order (caught in the pre-flight scan).

- [ ] **Step 1: Write failing tests**

```swift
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
```

- [ ] **Step 2: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanManagerTests`
Expected: FAIL — `DailyPlanManager` undefined.

- [ ] **Step 3: Implement `DailyPlanManager`**

`init` loads via `store.load(from: fileURL)`, keeping `fileURL` for subsequent saves. Every mutating method (`addBlock`/`removeBlock`/`updateBlock`/`commit`) mutates `plan` then calls `store.save(plan, to: fileURL)` (ignore/log thrown errors — don't crash the app on a save failure). `reloadIfNewDay(now:)`: if `!Calendar.current.isDate(plan.date, inSameDayAs: now)`, replace `plan` with `DailyPlan.empty(for: now)` and save. `block(covering:)`: among blocks where `startTime <= date && date < endTime`, return the first with `mode == .blocking` if any exist (sorted by `startTime`), else the first of any mode, else `nil`.

- [ ] **Step 4: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanManagerTests`
Expected: PASS (5 tests)

- [ ] **Step 5: Commit**

```bash
git add W8ASec/DailyPlan/Models/DailyPlanManager.swift W8ASecTests/DailyPlanManagerTests.swift
git commit -m "feat: add DailyPlanManager with overlap-resolved lookup"
```

---

### Task 3: DailyPlanScheduler

**Files:**
- Create: `W8ASec/Scheduling/DailyPlanScheduler.swift`
- Test: `W8ASecTests/DailyPlanSchedulerTests.swift`

**Interfaces:**
- Consumes: `DailyPlanManager` (Task 2), `TimeBlock` (Task 1)
- Produces:
  ```swift
  final class DailyPlanScheduler: ObservableObject {
      enum Status: Equatable {
          case freeTime
          case blocking(TimeBlock)
          case gap
          case unplannedDay
      }
      @Published private(set) var status: Status
      init(planManager: DailyPlanManager, onStatusChange: @escaping (Status) -> Void = { _ in })
      func start()
      func stop()
      func evaluateNow(now: Date = Date())
  }
  ```

- [ ] **Step 1: Write failing tests**

```swift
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
```

- [ ] **Step 2: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanSchedulerTests`
Expected: FAIL — `DailyPlanScheduler` undefined.

- [ ] **Step 3: Implement `DailyPlanScheduler`**

`evaluateNow(now:)` calls `planManager.reloadIfNewDay(now: now)`, computes the new status (`!plan.committed` → `.unplannedDay`; else `planManager.block(covering: now)` → `.blocking`/`.freeTime` by its `mode`; else `.gap`), and only assigns `status`/calls `onStatusChange` when the computed value differs from the current `status`. `start()` schedules a repeating `Timer` (15–30s interval) calling `evaluateNow()` and calls `evaluateNow()` immediately; `stop()` invalidates it. Mirror `BreakScheduler`'s existing `Timer` setup style for consistency.

- [ ] **Step 4: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanSchedulerTests`
Expected: PASS (6 tests)

- [ ] **Step 5: Commit**

```bash
git add W8ASec/Scheduling/DailyPlanScheduler.swift W8ASecTests/DailyPlanSchedulerTests.swift
git commit -m "feat: add DailyPlanScheduler status evaluation"
```

---

### Task 4: CalendarDefaultModeStore

**Files:**
- Create: `W8ASec/DailyPlan/CalendarDefaultModeStore.swift`
- Test: `W8ASecTests/CalendarDefaultModeStoreTests.swift`

**Interfaces:**
- Consumes: `TimeBlock.Mode` (Task 1)
- Produces:
  ```swift
  final class CalendarDefaultModeStore {
      init(userDefaults: UserDefaults = .standard, key: String = "dailyPlan.calendarDefaultModes")
      func defaultMode(for calendarIdentifier: String) -> TimeBlock.Mode   // fallback .blocking
      func setDefaultMode(_ mode: TimeBlock.Mode, for calendarIdentifier: String)
  }
  ```

Keyed purely by calendar identifier string, regardless of which provider (Apple or Google) produced it — Apple's `EKCalendar.calendarIdentifier` and Google's calendar `id` values don't collide in practice, so no provider tag is needed in the key.

- [ ] **Step 1: Write failing tests**

```swift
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
```

- [ ] **Step 2: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/CalendarDefaultModeStoreTests`
Expected: FAIL — `CalendarDefaultModeStore` undefined.

- [ ] **Step 3: Implement `CalendarDefaultModeStore`**

Store a `[String: TimeBlock.Mode]` encoded as JSON `Data` under `key` in `userDefaults`. `defaultMode(for:)` decodes the dictionary (empty if absent/corrupt) and returns `dict[calendarIdentifier] ?? .blocking`. `setDefaultMode` decodes, mutates, re-encodes, writes back.

- [ ] **Step 4: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/CalendarDefaultModeStoreTests`
Expected: PASS (3 tests)

- [ ] **Step 5: Commit**

```bash
git add W8ASec/DailyPlan/CalendarDefaultModeStore.swift W8ASecTests/CalendarDefaultModeStoreTests.swift
git commit -m "feat: add per-calendar default blocking mode store"
```

---

### Task 5: Entitlements + shared provider types + Apple Calendar/Reminders providers

**Files:**
- Modify: `W8ASec.xcodeproj` signing & capabilities (Calendars + Reminders + network client)
- Create: `W8ASec/DailyPlan/Providers/ScheduleItem.swift`
- Create: `W8ASec/DailyPlan/Providers/CalendarProvider.swift`
- Create: `W8ASec/DailyPlan/Providers/ReminderProvider.swift`
- Create: `W8ASec/DailyPlan/Providers/EventKitCalendarProvider.swift`
- Create: `W8ASec/DailyPlan/Providers/EventKitReminderProvider.swift`
- Test: `W8ASecTests/EventKitCalendarProviderTests.swift`

**Interfaces:**
- Produces:
  ```swift
  struct ScheduleItem: Identifiable, Equatable {
      enum Kind: String { case event, reminder }
      let id: String
      let kind: Kind
      let title: String
      let startTime: Date?
      let endTime: Date?
      let calendarIdentifier: String
  }

  struct ScheduleCalendar: Identifiable, Equatable {
      let id: String
      let title: String
  }

  enum ScheduleProviderError: Error, Equatable { case accessDenied, networkFailure }

  protocol CalendarProvider {
      var providerID: String { get }
      func requestAccess() async -> Bool
      func fetchTodayEvents() async throws -> [ScheduleItem]
      func calendars() async throws -> [ScheduleCalendar]   // async throws: Google's variant is a network call
  }

  protocol ReminderProvider {
      func requestAccess() async -> Bool
      func fetchReminders(dueBy: Date) async throws -> [ScheduleItem]
  }

  final class EventKitCalendarProvider: CalendarProvider {
      let providerID = "apple"
      static func statusAllowsFetch(_ status: EKAuthorizationStatus) -> Bool
      init(eventStore: EKEventStore = EKEventStore())
      // + CalendarProvider conformance
  }

  final class EventKitReminderProvider: ReminderProvider {
      init(eventStore: EKEventStore = EKEventStore())
      // + ReminderProvider conformance
  }
  ```

- [ ] **Step 1: In Xcode, add the Calendars, Reminders, and Outgoing Network Connections capabilities via Signing & Capabilities for the `W8ASec` target**

This must be done through Xcode's UI (not a hand-edited `project.pbxproj`) so Xcode generates `W8ASec.entitlements` and correctly carries over the existing `com.apple.security.app-sandbox = true` entitlement rather than risking it being dropped. Add:
- Entitlement keys: `com.apple.security.personal-information.calendars = true`, `com.apple.security.personal-information.reminders = true`, `com.apple.security.network.client = true` (needed later for Google Calendar, add now so Task 6 doesn't need a second entitlements change).
- Build settings (Info.plist usage strings): `INFOPLIST_KEY_NSCalendarsUsageDescription` and `INFOPLIST_KEY_NSRemindersFullAccessUsageDescription`, each set to a short sentence explaining the daily-plan feature needs calendar/reminders access to build today's schedule.

Expected result: `W8ASec.xcodeproj/project.pbxproj` now references a `W8ASec.entitlements` file via `CODE_SIGN_ENTITLEMENTS` in both Debug and Release configs, and that file still contains `com.apple.security.app-sandbox = true`.

- [ ] **Step 2: Write failing tests for the testable pure logic (authorization-status gating), not live EventKit access**

```swift
import Testing
import EventKit
@testable import W8ASec

struct EventKitCalendarProviderTests {
    @Test func fullAccessStatusAllowsFetch() {
        #expect(EventKitCalendarProvider.statusAllowsFetch(.fullAccess) == true)
    }

    @Test func deniedOrNotDeterminedStatusesDoNotAllowFetch() {
        #expect(EventKitCalendarProvider.statusAllowsFetch(.denied) == false)
        #expect(EventKitCalendarProvider.statusAllowsFetch(.notDetermined) == false)
        #expect(EventKitCalendarProvider.statusAllowsFetch(.restricted) == false)
    }
}
```

- [ ] **Step 3: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/EventKitCalendarProviderTests`
Expected: FAIL — `EventKitCalendarProvider` undefined.

- [ ] **Step 4: Implement `ScheduleItem`/`ScheduleCalendar`/`ScheduleProviderError`/`CalendarProvider`/`ReminderProvider`/`EventKitCalendarProvider`/`EventKitReminderProvider`**

`statusAllowsFetch` returns `true` only for `.fullAccess` — `false` for `.denied`, `.notDetermined`, `.restricted`, `.writeOnly`. `EventKitCalendarProvider.requestAccess()` calls `eventStore.requestFullAccessToEvents()` (catch and return `false` on throw). `fetchTodayEvents()` checks `statusAllowsFetch(EKEventStore.authorizationStatus(for: .event))` first and `throw ScheduleProviderError.accessDenied` if not allowed, before touching the store further (this is what step 2's tests pin); otherwise builds `eventStore.predicateForEvents(withStart: Calendar.current.startOfDay(for: Date()), end: <next midnight>, calendars: nil)` + `eventStore.events(matching:)`, mapped to `ScheduleItem(kind: .event, startTime: event.startDate, endTime: event.endDate, ...)`. `calendars()` is declared `async throws` to match the shared protocol (Google's implementation needs it; `EventKitCalendarProvider`'s body simply doesn't suspend or throw in practice) and returns `eventStore.calendars(for: .event)` mapped to `ScheduleCalendar`. `EventKitReminderProvider.requestAccess()` calls `requestFullAccessToReminders()`; `fetchReminders(dueBy:)` wraps the completion-based `eventStore.fetchReminders(matching: eventStore.predicateForIncompleteReminders(withDueDateStarting: Date(), ending: dueBy, calendars: nil), completion:)` in `withCheckedContinuation`, guarding against double-resume by only ever calling `continuation.resume` once inside the completion closure; maps to `ScheduleItem(kind: .reminder, startTime: reminder.dueDateComponents?.date, endTime: nil, ...)` (reminders may have `startTime == nil` — leave `endTime` as `nil` too, matching the Review Focus item for items with no explicit time).

- [ ] **Step 5: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/EventKitCalendarProviderTests`
Expected: PASS (2 tests)

- [ ] **Step 6: Build the app and manually verify the permission prompt**

Run the app, trigger a code path that calls `requestAccess()` on both providers (temporary call is fine, removed once Task 13 wires this for real) and confirm macOS prompts for Calendar and Reminders access, and that granting it lets `fetchTodayEvents()`/`fetchReminders(dueBy:)` return real data without crashing.

- [ ] **Step 7: Commit**

```bash
git add W8ASec/DailyPlan/Providers/ScheduleItem.swift W8ASec/DailyPlan/Providers/CalendarProvider.swift W8ASec/DailyPlan/Providers/ReminderProvider.swift W8ASec/DailyPlan/Providers/EventKitCalendarProvider.swift W8ASec/DailyPlan/Providers/EventKitReminderProvider.swift W8ASecTests/EventKitCalendarProviderTests.swift W8ASec.xcodeproj W8ASec/W8ASec.entitlements
git commit -m "feat: add Apple Calendar/Reminders providers with required entitlements"
```

---

### Task 6: Google Calendar OAuth provider

*Architecture/judgment-heavy — use the most capable available model for both implementer and reviewer (per Global Constraints).*

**Files:**
- Create: `W8ASec/DailyPlan/Providers/KeychainTokenStore.swift`
- Create: `W8ASec/DailyPlan/Providers/GoogleOAuthClient.swift`
- Create: `W8ASec/DailyPlan/Providers/GoogleCalendarProvider.swift`
- Modify: `W8ASec.xcodeproj` (register the OAuth redirect URL scheme via `CFBundleURLTypes`)
- Test: `W8ASecTests/GoogleOAuthClientTests.swift`

**Interfaces:**
- Consumes: `ScheduleItem`, `ScheduleCalendar`, `ScheduleProviderError`, `CalendarProvider` (Task 5)
- Produces:
  ```swift
  struct GoogleOAuthToken: Codable, Equatable {
      let accessToken: String
      let refreshToken: String
      let expiresAt: Date
  }

  final class KeychainTokenStore {
      init(service: String = "com.w8asec.google-oauth")
      func load() -> GoogleOAuthToken?
      func save(_ token: GoogleOAuthToken)
      func clear()
  }

  final class GoogleOAuthClient {
      init(clientID: String, redirectURI: String, tokenStore: KeychainTokenStore = KeychainTokenStore())
      var isConnected: Bool { get }   // tokenStore.load() != nil
      func connect() async throws -> GoogleOAuthToken       // drives ASWebAuthenticationSession consent
      func validAccessToken() async throws -> String        // returns cached token, refreshing via the refresh token if expired
      func disconnect()                                     // tokenStore.clear()
      static func isExpired(_ token: GoogleOAuthToken, now: Date) -> Bool
  }

  final class GoogleCalendarProvider: CalendarProvider {
      let providerID = "google"
      init(oauthClient: GoogleOAuthClient)
      // + CalendarProvider conformance, backed by Calendar API v3 `events.list`/`calendarList.list` over URLSession using `oauthClient.validAccessToken()`
  }
  ```

- [ ] **Step 1: In Xcode, register the OAuth redirect URL scheme**

Add a `CFBundleURLTypes` entry (via `INFOPLIST_KEY_` build settings or Xcode's Info tab) declaring a custom URL scheme, e.g. `w8asec-oauth`, so `https://accounts.google.com/...` can redirect back into the app after consent via `w8asec-oauth:/oauth2redirect` and `ASWebAuthenticationSession` can intercept it. Document in a code comment (not committed as a secret) that the user must register this same redirect URI in their Google Cloud OAuth client configuration.

- [ ] **Step 2: Write failing tests for the testable pure logic (token expiry), not live OAuth/network calls**

```swift
import Testing
import Foundation
@testable import W8ASec

struct GoogleOAuthClientTests {
    @Test func tokenIsExpiredWhenExpiresAtIsInThePast() {
        let token = GoogleOAuthToken(accessToken: "a", refreshToken: "r", expiresAt: Date().addingTimeInterval(-10))
        #expect(GoogleOAuthClient.isExpired(token, now: Date()) == true)
    }

    @Test func tokenIsNotExpiredWhenExpiresAtIsInTheFuture() {
        let token = GoogleOAuthToken(accessToken: "a", refreshToken: "r", expiresAt: Date().addingTimeInterval(3600))
        #expect(GoogleOAuthClient.isExpired(token, now: Date()) == false)
    }

    @Test func keychainTokenStoreRoundTripsAndClears() {
        let store = KeychainTokenStore(service: "com.w8asec.google-oauth.test.\(UUID().uuidString)")
        #expect(store.load() == nil)
        let token = GoogleOAuthToken(accessToken: "a", refreshToken: "r", expiresAt: Date().addingTimeInterval(3600))
        store.save(token)
        #expect(store.load() == token)
        store.clear()
        #expect(store.load() == nil)
    }
}
```

- [ ] **Step 3: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/GoogleOAuthClientTests`
Expected: FAIL — types undefined.

- [ ] **Step 4: Implement `KeychainTokenStore` and `GoogleOAuthClient`'s pure logic**

`KeychainTokenStore` uses `SecItemAdd`/`SecItemCopyMatching`/`SecItemDelete` against a generic-password item keyed by `service`, storing the JSON-encoded `GoogleOAuthToken` as the item's data. `isExpired(_:now:)` returns `now >= token.expiresAt`. `connect()` presents an `ASWebAuthenticationSession` pointed at Google's OAuth consent URL (`https://accounts.google.com/o/oauth2/v2/auth` with `client_id`, `redirect_uri`, `scope=https://www.googleapis.com/auth/calendar.readonly`, `response_type=code`), captures the returned `code` from the callback URL, exchanges it at `https://oauth2.googleapis.com/token` for an access/refresh token pair via `URLSession`, builds a `GoogleOAuthToken`, saves it via `tokenStore`, and returns it — on any failure, `throw ScheduleProviderError.networkFailure` rather than crash. `validAccessToken()` loads the stored token (throwing `.accessDenied` if none), refreshes it via the refresh-token grant if `isExpired`, re-saving the refreshed token, and returns the access token string; a refresh failure (e.g. revoked) clears the stored token via `tokenStore.clear()` and throws `.accessDenied` so the caller can prompt to reconnect (Review Focus item). `disconnect()` calls `tokenStore.clear()`.

- [ ] **Step 5: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/GoogleOAuthClientTests`
Expected: PASS (3 tests)

- [ ] **Step 6: Implement `GoogleCalendarProvider`**

`fetchTodayEvents()`: `let token = try await oauthClient.validAccessToken()`, then `GET https://www.googleapis.com/calendar/v3/calendars/primary/events` (or iterate `calendarList.list` results if supporting more than the primary calendar) with `Authorization: Bearer \(token)`, `timeMin`/`timeMax` set to today's bounds; decode the JSON response and map each item to `ScheduleItem(kind: .event, startTime:, endTime:, calendarIdentifier:)`. Any non-2xx response or `URLSession` error is caught and rethrown as `ScheduleProviderError.networkFailure` (Review Focus item — never crash the UI on an API/network hiccup). `calendars()` (already `async throws` per Task 5's protocol) similarly calls `calendarList.list` and maps to `[ScheduleCalendar]`.

- [ ] **Step 7: Build and manually verify the OAuth connect flow**

Using a Google Cloud OAuth client the user has created (web or installed-app type, with the redirect URI from Step 1 registered), run the app, trigger `GoogleOAuthClient.connect()` from a temporary debug action, confirm the system presents the Google consent screen, and that after granting access `fetchTodayEvents()` returns real events from the connected Google account.

- [ ] **Step 8: Commit**

```bash
git add W8ASec/DailyPlan/Providers/KeychainTokenStore.swift W8ASec/DailyPlan/Providers/GoogleOAuthClient.swift W8ASec/DailyPlan/Providers/GoogleCalendarProvider.swift W8ASec/DailyPlan/Providers/CalendarProvider.swift W8ASec.xcodeproj W8ASecTests/GoogleOAuthClientTests.swift
git commit -m "feat: add Google Calendar OAuth provider via ASWebAuthenticationSession"
```

---

### Task 7: CalendarProviderFactory (active-provider selection)

**Files:**
- Create: `W8ASec/DailyPlan/Providers/CalendarProviderFactory.swift`
- Test: `W8ASecTests/CalendarProviderFactoryTests.swift`

**Interfaces:**
- Consumes: `CalendarProvider`, `EventKitCalendarProvider` (Task 5), `GoogleCalendarProvider`/`GoogleOAuthClient` (Task 6)
- Produces:
  ```swift
  final class CalendarProviderFactory {
      init(userDefaults: UserDefaults = .standard, key: String = "dailyPlan.activeCalendarProvider", googleOAuthClient: GoogleOAuthClient)
      var activeProviderID: String   // "apple" (default) or "google", get/set, persisted via userDefaults
      func active() -> CalendarProvider
  }
  ```

- [ ] **Step 1: Write failing tests**

```swift
import Testing
import Foundation
@testable import W8ASec

struct CalendarProviderFactoryTests {
    @Test func defaultsToApple() {
        let defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
        let factory = CalendarProviderFactory(userDefaults: defaults, googleOAuthClient: GoogleOAuthClient(clientID: "x", redirectURI: "y"))
        #expect(factory.activeProviderID == "apple")
        #expect(factory.active() is EventKitCalendarProvider)
    }

    @Test func settingGoogleSwitchesActiveProvider() {
        let defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
        let factory = CalendarProviderFactory(userDefaults: defaults, googleOAuthClient: GoogleOAuthClient(clientID: "x", redirectURI: "y"))
        factory.activeProviderID = "google"
        #expect(factory.active() is GoogleCalendarProvider)
    }
}
```

- [ ] **Step 2: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/CalendarProviderFactoryTests`
Expected: FAIL — `CalendarProviderFactory` undefined.

- [ ] **Step 3: Implement `CalendarProviderFactory`**

`activeProviderID` get/set reads/writes `userDefaults.string(forKey: key) ?? "apple"`. `active()` returns a fresh `EventKitCalendarProvider()` when `activeProviderID == "apple"`, else `GoogleCalendarProvider(oauthClient: googleOAuthClient)`.

- [ ] **Step 4: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/CalendarProviderFactoryTests`
Expected: PASS (2 tests)

- [ ] **Step 5: Commit**

```bash
git add W8ASec/DailyPlan/Providers/CalendarProviderFactory.swift W8ASecTests/CalendarProviderFactoryTests.swift
git commit -m "feat: add CalendarProviderFactory for Apple/Google provider selection"
```

---

### Task 8: Extract FullScreenOverlayWindowController from BreakOverlayWindowController

*Architecture/judgment-heavy — use the most capable available model for both implementer and reviewer (per Global Constraints).*

**Files:**
- Create: `W8ASec/Overlay/FullScreenOverlayWindowController.swift`
- Modify: `W8ASec/BreakOverlay/BreakOverlayWindowController.swift`

**Interfaces:**
- Produces:
  ```swift
  final class FullScreenOverlayWindowController: NSObject {
      func show(window: NSWindow)
      func dismiss(completion: (() -> Void)?)
      func forceDismiss()
      var isShowing: Bool { get }
  }
  ```
- Consumes (unchanged, by `BreakOverlayWindowController`): its existing `BreakOverlayWindow`/`KeyboardHandler`/`BreakOverlayView` wiring.

- [ ] **Step 1: Implement `FullScreenOverlayWindowController`**

Move the window-lifecycle mechanics out of `BreakOverlayWindowController.swift` verbatim: the shielding-level configuration (`win.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) - 1)`, `.canJoinAllSpaces/.fullScreenAuxiliary/.stationary`, opaque black, no shadow), `NSApp.presentationOptions`/`NSCursor.hide()/.unhide()` toggling, the `screenChangeObserver` + `handleScreenChange()` repositioning, the fade-out `dismiss()` via `NSAnimationContext`, and `forceDismiss()`. `show(window:)` takes an already-constructed, already-styled `NSWindow` from the caller (the caller builds its own `BreakOverlayWindow`/future `DailyPlanOverlayWindow` subclass and content view), applies the shared presentation/show logic, and retains it internally; `dismiss`/`forceDismiss` operate on that retained window and clear it when done.

- [ ] **Step 2: Modify `BreakOverlayWindowController` to delegate to it**

Keep `BreakOverlayWindowController`'s own `BreakOverlayWindow` subclass, `KeyboardHandler`, and `BreakOverlayView` construction exactly as they are. Change `show()` to build the window as before, then call an internal `FullScreenOverlayWindowController` instance's `show(window:)` instead of performing the window-level/presentation-options logic itself. Change `dismiss()`/`forceDismiss()` to delegate likewise. `BreakOverlayWindowController`'s own public method signatures (`show()`, `dismiss()`, `forceDismiss()`) must not change, so `AppDelegate` requires no edits for this task.

- [ ] **Step 3: Build and manually re-verify existing break-overlay behavior is unchanged**

Run the app, trigger a break (e.g. via the existing debug/fire-now path) and confirm: the overlay appears full-screen with menu bar/dock/cursor hidden, the hold-spacebar-2s-to-skip affordance still works (unless force-break is enabled), the fade-out dismiss animation still plays, and putting the Mac to sleep/waking it still force-dismisses and restarts correctly. Also resize/reconnect a display (or at minimum trigger `NSApplication.didChangeScreenParametersNotification` if there's a convenient way) to confirm the overlay still repositions.

- [ ] **Step 4: Commit**

```bash
git add W8ASec/Overlay/FullScreenOverlayWindowController.swift W8ASec/BreakOverlay/BreakOverlayWindowController.swift
git commit -m "refactor: extract FullScreenOverlayWindowController from BreakOverlayWindowController"
```

---

### Task 9: TimeGridMath

**Files:**
- Create: `W8ASec/DailyPlan/TimeGridMath.swift`
- Test: `W8ASecTests/TimeGridMathTests.swift`

**Interfaces:**
- Produces:
  ```swift
  enum TimeGridMath {
      static func time(forYFraction fraction: CGFloat, dayStart: Date, snappingToMinutes: Int) -> Date
      static func yFraction(for date: Date, dayStart: Date) -> CGFloat
  }
  ```

- [ ] **Step 1: Write failing tests**

```swift
import Testing
import Foundation
@testable import W8ASec

struct TimeGridMathTests {
    @Test func midpointFractionSnapsToNoon() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        let result = TimeGridMath.time(forYFraction: 0.5, dayStart: dayStart, snappingToMinutes: 15)
        let expected = dayStart.addingTimeInterval(12 * 3600)
        #expect(abs(result.timeIntervalSince(expected)) < 1)
    }

    @Test func fractionSnapsToNearestFifteenMinutes() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        // 0.30208333 of a day = 7h15m10s -> should snap to 7h15m
        let result = TimeGridMath.time(forYFraction: 0.30208333, dayStart: dayStart, snappingToMinutes: 15)
        let expected = dayStart.addingTimeInterval(7 * 3600 + 15 * 60)
        #expect(abs(result.timeIntervalSince(expected)) < 1)
    }

    @Test func fractionIsClampedToWithinTheDay() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        let below = TimeGridMath.time(forYFraction: -0.5, dayStart: dayStart, snappingToMinutes: 15)
        let above = TimeGridMath.time(forYFraction: 1.5, dayStart: dayStart, snappingToMinutes: 15)
        #expect(below == dayStart)
        #expect(above == dayStart.addingTimeInterval(24 * 3600))
    }

    @Test func yFractionIsInverseOfTime() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        let date = dayStart.addingTimeInterval(6 * 3600)
        #expect(abs(TimeGridMath.yFraction(for: date, dayStart: dayStart) - 0.25) < 0.0001)
    }
}
```

- [ ] **Step 2: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/TimeGridMathTests`
Expected: FAIL — `TimeGridMath` undefined.

- [ ] **Step 3: Implement `TimeGridMath`**

Clamp `fraction` to `0...1` first. Compute raw seconds as `fraction * 86400`, snap to the nearest multiple of `snappingToMinutes * 60`, add to `dayStart`. `yFraction` is the inverse: `date.timeIntervalSince(dayStart) / 86400`.

- [ ] **Step 4: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/TimeGridMathTests`
Expected: PASS (4 tests)

- [ ] **Step 5: Commit**

```bash
git add W8ASec/DailyPlan/TimeGridMath.swift W8ASecTests/TimeGridMathTests.swift
git commit -m "feat: add TimeGridMath for drop-position-to-time conversion"
```

---

### Task 10: Planner UI — auto-synced event grid + reminder drag pane

**Files:**
- Modify: `W8ASec/DailyPlan/Models/DailyPlanManager.swift` (add `syncCalendarEvents`)
- Modify: `W8ASecTests/DailyPlanManagerTests.swift` (add sync tests)
- Create: `W8ASec/DailyPlan/ScheduleItemTransfer.swift`
- Create: `W8ASec/DailyPlan/TimeBlockFactory.swift`
- Create: `W8ASec/DailyPlan/TimeGridView.swift`
- Create: `W8ASec/DailyPlan/UnplacedReminderListView.swift`
- Create: `W8ASec/DailyPlan/DailyPlannerView.swift`
- Test: `W8ASecTests/TimeBlockFactoryTests.swift`

**Interfaces:**
- Consumes: `TimeGridMath` (Task 9), `DailyPlanManager` (Task 2), `CalendarProvider`/`CalendarProviderFactory` (Tasks 5–7), `EventKitReminderProvider` (Task 5), `CalendarDefaultModeStore`/`ScheduleItem` (Tasks 4, 5)
- Produces:
  ```swift
  // extends DailyPlanManager (Task 2):
  extension DailyPlanManager {
      func syncCalendarEvents(_ items: [ScheduleItem], defaultModeStore: CalendarDefaultModeStore)
  }

  enum TimeBlockFactory {
      static func makeBlock(from item: ScheduleItem, droppedAtYFraction fraction: CGFloat, dayStart: Date, defaultModeStore: CalendarDefaultModeStore) -> TimeBlock
  }
  ```
  and `DailyPlannerView(planManager: DailyPlanManager, calendarProviderFactory: CalendarProviderFactory, reminderProvider: ReminderProvider = EventKitReminderProvider(), defaultModeStore: CalendarDefaultModeStore = CalendarDefaultModeStore())` — the view used by both the forced overlay (Task 11) and the non-forced edit window (Task 12/13).

- [ ] **Step 1: Write failing tests for `DailyPlanManager.syncCalendarEvents`**

```swift
// append to W8ASecTests/DailyPlanManagerTests.swift's DailyPlanManagerTests struct

@Test func syncCalendarEventsAddsNewBlockForUnseenEvent() {
    let (manager, _) = makeManager()
    let store = CalendarDefaultModeStore(userDefaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
    let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: Date(), endTime: Date().addingTimeInterval(1800), calendarIdentifier: "cal-1")
    manager.syncCalendarEvents([item], defaultModeStore: store)
    #expect(manager.plan.blocks.count == 1)
    #expect(manager.plan.blocks.first?.sourceItemIdentifier == "evt-1")
}

@Test func syncCalendarEventsDoesNotDuplicateOnReSync() {
    let (manager, _) = makeManager()
    let store = CalendarDefaultModeStore(userDefaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
    let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: Date(), endTime: Date().addingTimeInterval(1800), calendarIdentifier: "cal-1")
    manager.syncCalendarEvents([item], defaultModeStore: store)
    manager.syncCalendarEvents([item], defaultModeStore: store)
    #expect(manager.plan.blocks.count == 1)
}

@Test func syncCalendarEventsPreservesUserOverriddenMode() {
    let (manager, _) = makeManager()
    let store = CalendarDefaultModeStore(userDefaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
    let item = ScheduleItem(id: "evt-1", kind: .event, title: "Standup", startTime: Date(), endTime: Date().addingTimeInterval(1800), calendarIdentifier: "cal-1")
    manager.syncCalendarEvents([item], defaultModeStore: store)
    var overridden = manager.plan.blocks[0]
    overridden.mode = .allowed
    manager.updateBlock(overridden)
    manager.syncCalendarEvents([item], defaultModeStore: store)
    #expect(manager.plan.blocks.first(where: { $0.sourceItemIdentifier == "evt-1" })?.mode == .allowed)
}
```

Note: `makeManager()` is the private helper already defined in `DailyPlanManagerTests` (Task 2) — reuse it, don't redefine it.

- [ ] **Step 2: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanManagerTests`
Expected: FAIL — `syncCalendarEvents` undefined.

- [ ] **Step 3: Implement `DailyPlanManager.syncCalendarEvents`**

For each `item`, if a block with matching `sourceItemIdentifier` already exists, update its `title`/`startTime`/`endTime` in place but leave its existing `mode` untouched (preserves user overrides — this is what the Review Focus item and the last test pin); otherwise append a new `TimeBlock` built from `item` with `mode = defaultModeStore.defaultMode(for: item.calendarIdentifier)`. Does not remove blocks for items no longer present in `items` (deliberately — avoids wiping plan data on a transient fetch failure). Saves via the same `store.save` path as the other mutating methods.

- [ ] **Step 4: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/DailyPlanManagerTests`
Expected: PASS (8 tests)

- [ ] **Step 5: Commit**

```bash
git add W8ASec/DailyPlan/Models/DailyPlanManager.swift W8ASecTests/DailyPlanManagerTests.swift
git commit -m "feat: add calendar-event sync to DailyPlanManager"
```

- [ ] **Step 6: Write failing tests for `TimeBlockFactory`**

```swift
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
```

- [ ] **Step 7: Run tests, confirm they fail**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/TimeBlockFactoryTests`
Expected: FAIL — `TimeBlockFactory` undefined.

- [ ] **Step 8: Implement `TimeBlockFactory`**

`startTime = TimeGridMath.time(forYFraction: fraction, dayStart: dayStart, snappingToMinutes: 15)`. `endTime = item.endTime != nil ? max(item.endTime!, startTime.addingTimeInterval(60)) : startTime.addingTimeInterval(3600)` (if the item had no explicit end time — the normal case for a reminder — default to a 1-hour block; this is what pins the Review Focus item for items with no explicit time). `mode = defaultModeStore.defaultMode(for: item.calendarIdentifier)`. `sourceItemIdentifier = item.id`, `sourceKind = .reminder` (only reminders flow through this factory now — events arrive via `DailyPlanManager.syncCalendarEvents` instead), `sourceCalendarIdentifier = item.calendarIdentifier`, `title = item.title`.

- [ ] **Step 9: Run tests, confirm they pass**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS' -only-testing:W8ASecTests/TimeBlockFactoryTests`
Expected: PASS (2 tests)

- [ ] **Step 10: Commit**

```bash
git add W8ASec/DailyPlan/TimeBlockFactory.swift W8ASecTests/TimeBlockFactoryTests.swift
git commit -m "feat: add TimeBlockFactory for building blocks from dropped reminders"
```

- [ ] **Step 11: Implement `ScheduleItemTransfer`**

`Transferable`/`Codable` wrapper carrying a `ScheduleItem`'s fields (id, kind, title, startTime, endTime, calendarIdentifier) for drag payloads — always a reminder in practice, but the wrapper itself doesn't need to assume that.

- [ ] **Step 12: Implement `UnplacedReminderListView`**

`List` of reminder `ScheduleItem`s fetched on `.task` via `reminderProvider.fetchReminders(dueBy: <end of this week>)` (call `reminderProvider.requestAccess()` first if not yet authorized; "end of this week" = `Calendar.current.dateInterval(of: .weekOfYear, for: Date())!.end`), filtered to exclude any whose `id` matches a `TimeBlock.sourceItemIdentifier` already in `planManager.plan.blocks`. Each row is `.draggable(ScheduleItemTransfer(item))`. On a thrown `ScheduleProviderError.accessDenied`, show an inline "Reminders access needed" message instead of crashing (Review Focus item).

- [ ] **Step 13: Implement `TimeGridView`**

Renders 24 hour rows for today inside a `GeometryReader`. Each row is a `.dropDestination(for: ScheduleItemTransfer.self)` target for reminders only; on drop, call `TimeBlockFactory.makeBlock(from:droppedAtYFraction:dayStart:defaultModeStore:)` using the drop location's fraction within the grid, then `planManager.addBlock(...)` with the result. Calendar-event blocks and any previously-placed manual blocks render as rectangles positioned via `TimeGridMath.yFraction` — they appear here because `DailyPlannerView` (Step 14) already synced them into `planManager`, not because they were dropped. Tapping a block (synced event or manual) opens an edit sheet (title/start/end/mode fields) that calls `planManager.updateBlock(...)` on save, or `planManager.removeBlock(id:)` on delete. A `+` button adds a manual Free Time block via the same sheet, pre-filled with `mode = .freeTime` and no source identifiers.

- [ ] **Step 14: Implement `DailyPlannerView`**

`HSplitView` combining `TimeGridView` (Pane A) and `UnplacedReminderListView` (Pane B), both bound to the same `planManager`/`defaultModeStore`, plus a "Commit Plan" button (always enabled) calling `planManager.commit()`. On `.task` (view appearance): resolve `let calendarProvider = calendarProviderFactory.active()`, call `calendarProvider.requestAccess()` if needed, `let events = try await calendarProvider.fetchTodayEvents()`, then `planManager.syncCalendarEvents(events, defaultModeStore: defaultModeStore)` — this is what auto-populates Pane A. On a thrown `ScheduleProviderError` from the active provider, show an inline message appropriate to the error (`.accessDenied` → "Calendar access needed" / reconnect prompt for Google; `.networkFailure` → "Couldn't reach Google Calendar, try again" ) instead of crashing or leaving the pane silently empty (Review Focus item).

- [ ] **Step 15: Build and manually verify the full planner flow**

The forced overlay (Task 11) doesn't exist yet at this point in the build order, so verify `DailyPlannerView` standalone: temporarily host it in a plain debug `NSWindow`/`NSHostingController` (or a SwiftUI preview with live EventKit data), with Apple Calendar as the active provider. Confirm today's real events auto-appear as blocks in Pane A without being dragged, this week's reminders appear in Pane B, dragging one onto an hour row creates a correctly-timed block defaulting to the right mode, dragging a reminder with no due date still creates a valid block without crashing, tapping a block lets you edit/delete it, the `+` button adds a Free Time block, and "Commit Plan" calls through without requiring full-day coverage. Then switch the active provider to Google and confirm Pane A now syncs from Google Calendar instead. Remove the temporary debug host once confirmed (Task 11 embeds this view in the real overlay, Task 13 wires the rest).

- [ ] **Step 16: Commit**

```bash
git add W8ASec/DailyPlan/ScheduleItemTransfer.swift W8ASec/DailyPlan/TimeGridView.swift W8ASec/DailyPlan/UnplacedReminderListView.swift W8ASec/DailyPlan/DailyPlannerView.swift
git commit -m "feat: add two-pane planner with auto-synced events and draggable reminders"
```

---

### Task 11: Overlay presentations (DailyPlanOverlayWindowController, BlockDetailOverlayView, GapFillerOverlayView)

**Files:**
- Create: `W8ASec/DailyPlan/DailyPlanOverlayWindowController.swift`
- Create: `W8ASec/DailyPlan/BlockDetailOverlayView.swift`
- Create: `W8ASec/DailyPlan/GapFillerOverlayView.swift`

**Interfaces:**
- Consumes: `FullScreenOverlayWindowController` (Task 8), `DailyPlanScheduler.Status`/`TimeBlock` (Tasks 1, 3), `DailyPlanManager` (Task 2, for the gap-filler's "mark Free Time"/"add a block" actions), `DailyPlannerView` (Task 10 — already exists by this point, referenced directly, no forward-declaration needed)
- Produces:
  ```swift
  final class DailyPlanOverlayWindowController: NSObject {
      init(planManager: DailyPlanManager)
      func show(for status: DailyPlanScheduler.Status)
      func dismiss()
  }
  ```

- [ ] **Step 1: Implement `BlockDetailOverlayView`**

SwiftUI view taking a `TimeBlock`, showing title, formatted date, and `startTime`–`endTime` range (e.g. `DateFormatter`/`.formatted(date:time:)`), no countdown or skip affordance, on a plain full-bleed background (a fixed, non-customizable dark style for v1 — do not build a second customization panel).

- [ ] **Step 2: Implement `GapFillerOverlayView`**

SwiftUI view showing "Nothing planned right now" with two buttons: "Mark as Free Time" (calls a closure the controller wires to `planManager.addBlock(...)` with a `TimeBlock(mode: .freeTime)` spanning at least the next hour, then re-evaluates) and "Add a block" (opens a small sheet to enter title/start/end/mode, calling `planManager.addBlock(...)` on save).

- [ ] **Step 3: Implement `DailyPlanOverlayWindowController`**

Holds one `FullScreenOverlayWindowController` instance. `show(for:)`: if currently showing, call `dismiss()` first (simplest correct transition per the plan — no in-place content swap); builds a borderless `NSWindow` (same style as `BreakOverlayWindowController`'s window, but no keyboard spacebar handling needed) hosting, via `NSHostingView`, the view matching the status (`.unplannedDay` → `DailyPlannerView`, `.gap` → `GapFillerOverlayView`, `.blocking(let block)` → `BlockDetailOverlayView(block: block)`); calls `FullScreenOverlayWindowController.show(window:)`. `.freeTime` is handled by the caller (Task 13) calling `dismiss()` instead of `show(for:)`. `dismiss()` delegates to the shared controller's `dismiss`.

- [ ] **Step 4: Build and manually verify each presentation in isolation**

Temporarily call `show(for: .blocking(sampleBlock))`, `show(for: .gap)`, and `show(for: .unplannedDay)` (e.g. from a debug menu item or directly in `applicationDidFinishLaunching` behind a flag) to confirm each overlay renders full-screen correctly — including the real `DailyPlannerView` for `.unplannedDay` — and `dismiss()` fades it out. Remove the temporary trigger once confirmed (Task 13 wires the real trigger).

- [ ] **Step 5: Commit**

```bash
git add W8ASec/DailyPlan/DailyPlanOverlayWindowController.swift W8ASec/DailyPlan/BlockDetailOverlayView.swift W8ASec/DailyPlan/GapFillerOverlayView.swift
git commit -m "feat: add daily-plan overlay presentations for blocking/gap/unplanned states"
```

---

### Task 12: Calendar provider + per-calendar default settings UI

**Files:**
- Create: `W8ASec/Settings/CalendarProviderSettingsView.swift`
- Modify: `W8ASec/Settings/SettingsView.swift`

**Interfaces:**
- Consumes: `CalendarProviderFactory` (Task 7), `GoogleOAuthClient` (Task 6), `CalendarDefaultModeStore` (Task 4)

- [ ] **Step 1: Implement `CalendarProviderSettingsView`**

`Form` with: a `Picker("Calendar Source", selection: ...)` bound to `calendarProviderFactory.activeProviderID` ("Apple Calendar" / "Google Calendar"); when `"google"` is selected and `!googleOAuthClient.isConnected`, a "Connect Google Calendar" button calling `googleOAuthClient.connect()` (showing a spinner/error inline on failure, not crashing); below that, a `List` of the active provider's calendars (`calendarProviderFactory.active().calendars()`, fetched on appear/selection change) each with a per-row `Picker` for `TimeBlock.Mode` (`.blocking`/`.allowed` — `.freeTime` is not a calendar default, only a manual block type) bound through `CalendarDefaultModeStore.defaultMode(for:)`/`setDefaultMode(_:for:)`.

- [ ] **Step 2: Modify `SettingsView`**

Add a new `Section("Daily Plan")` containing a `NavigationLink("Calendar & Defaults", destination: CalendarProviderSettingsView())`, following the existing pattern used for the `NavigationLink` into `BreakCustomizationSettingsView`.

- [ ] **Step 3: Build and manually verify**

Open Settings, navigate to the new Daily Plan section, confirm Apple Calendar is selected by default and its calendars list with default-mode pickers; switch to Google Calendar, complete the connect flow, confirm its calendars list appears instead. Set a calendar's default to "Allow"; confirm a newly-synced event from that calendar (Task 10's `syncCalendarEvents`) defaults to `.allowed`.

- [ ] **Step 4: Commit**

```bash
git add W8ASec/Settings/CalendarProviderSettingsView.swift W8ASec/Settings/SettingsView.swift
git commit -m "feat: add calendar provider selection and per-calendar default settings page"
```

---

### Task 13: Non-forced edit window + AppDelegate/menu-bar wiring

**Files:**
- Create: `W8ASec/DailyPlan/DailyPlanWindowController.swift`
- Modify: `W8ASec/W8ASecApp.swift`
- Modify: `W8ASec/AppDelegate.swift`

**Interfaces:**
- Consumes: `DailyPlannerView` (Task 10), `DailyPlanManager`/`DailyPlanScheduler`/`DailyPlanOverlayWindowController` (Tasks 2, 3, 11), `CalendarProviderFactory`/`GoogleOAuthClient` (Tasks 6, 7)

- [ ] **Step 1: Implement `DailyPlanWindowController`**

Plain `NSWindowController` (titled, resizable, closable — not an overlay) hosting `DailyPlannerView` via `NSHostingController`, `func show()` brings it to front or creates it if needed — same shape as `SettingsWindowController`.

- [ ] **Step 2: Modify `W8ASecApp.swift`**

Add an "Edit Today's Plan" button in the menu-bar content view, calling `AppDelegate.shared?.dailyPlanWindowController?.show()`, next to the existing "Settings" button.

- [ ] **Step 3: Modify `AppDelegate.swift`**

Add properties: `dailyPlanManager: DailyPlanManager`, `dailyPlanScheduler: DailyPlanScheduler`, `dailyPlanOverlayWindowController: DailyPlanOverlayWindowController`, `dailyPlanWindowController: DailyPlanWindowController`, `googleOAuthClient: GoogleOAuthClient`, `calendarProviderFactory: CalendarProviderFactory`. In `applicationDidFinishLaunching`: instantiate all of them (construct `googleOAuthClient` with the user-supplied client ID/redirect URI — read from a config value, not hardcoded as a secret in source); set the scheduler's `onStatusChange` to call `dailyPlanOverlayWindowController.dismiss()` on `.freeTime` or `dailyPlanOverlayWindowController.show(for: status)` otherwise; call `dailyPlanScheduler.start()`. In the existing sleep handler: also call `dailyPlanScheduler.stop()` and `dailyPlanOverlayWindowController.dismiss()`. In the existing wake handler: also call `dailyPlanOverlayWindowController.dismiss()` then `dailyPlanScheduler.start()` (which calls `evaluateNow()` immediately, matching `BreakScheduler`'s restart-reevaluates pattern).

- [ ] **Step 4: Remove any temporary debug triggers added in Tasks 5/6/10/11**

Confirm no leftover ad-hoc calls to `requestAccess()`/`connect()`/`show(for:)` remain outside this real wiring.

- [ ] **Step 5: Build and manually run the full end-to-end flow**

Set the system clock just past midnight with no committed plan (or otherwise force `evaluateNow()` with an uncommitted plan) and confirm the full planner overlay appears and blocks the main screen, with today's events from the active provider already in the grid; build and commit a plan with a mix of `.blocking`/`.allowed`/`.freeTime` blocks (some auto-synced, some dragged-in reminders); confirm a `.blocking` block shows `BlockDetailOverlayView` when active and clears when it ends; confirm an uncovered gap shows `GapFillerOverlayView` and "Mark as Free Time" clears it; confirm "Edit Today's Plan" from the menu bar opens a normal, dismissable window at any time; confirm switching calendar providers in Settings changes what Pane A syncs from; confirm sleep/wake behaves like the existing break overlay (dismissed on sleep, re-evaluated on wake).

- [ ] **Step 6: Run the full test suite**

Run: `xcodebuild test -scheme W8ASec -destination 'platform=macOS'`
Expected: all tests (existing + new) PASS.

- [ ] **Step 7: Commit**

```bash
git add W8ASec/DailyPlan/DailyPlanWindowController.swift W8ASec/W8ASecApp.swift W8ASec/AppDelegate.swift
git commit -m "feat: wire daily-plan scheduler, providers, overlay, and edit window into the app"
```
