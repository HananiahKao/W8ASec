# Diary Removal Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove all diary-related code, UI, and persistence from W8ASec to refocus the app as a pure break reminder tool.

**Architecture:** Diary feature is cleanly isolated in DiaryPanel/, AI/, Scheduling/DiaryScheduler.swift, and Persistence/DiaryEntry.swift + DiaryStore.swift. Removal involves deleting these modules and cleaning up references in AppDelegate, W8ASecApp, and Settings. Break reminder system remains completely untouched.

**Tech Stack:** Swift, SwiftUI, AppKit, @AppStorage user defaults

## Global Constraints

- Break reminder system must remain fully functional after removal
- No dangling imports or references to removed classes
- No compiler errors or warnings
- Settings UI shows only break-related options
- App builds and runs cleanly

---

## Task 1: Delete DiaryPanel folder

**Files:**
- Delete: `W8ASec/DiaryPanel/` (entire folder)
  - DiaryPanelView.swift
  - DiaryPanelWindowController.swift
  - DiaryEditorView.swift
  - AICompanionView.swift
  - DiarySidebarView.swift
  - DiaryNavigationState.swift
  - DiaryExporter.swift

**Interfaces:**
- Consumes: None (this is a leaf module)
- Produces: Removes DiaryPanelWindowController, DiaryPanelView, and all related types

- [ ] **Step 1: Delete the DiaryPanel folder**

```bash
rm -rf W8ASec/DiaryPanel/
```

- [ ] **Step 2: Verify deletion**

```bash
ls W8ASec/ | grep -i diary
# Should show no DiaryPanel, but DiaryEntry and DiaryStore still present
```

- [ ] **Step 3: Commit**

```bash
git add -u W8ASec/DiaryPanel/
git commit -m "Remove DiaryPanel folder (UI layer)"
```

---

## Task 2: Delete AI folder

**Files:**
- Delete: `W8ASec/AI/` (entire folder)
  - AICompanionSession.swift

**Interfaces:**
- Consumes: None (Apple Intelligence reflection only; diary-only)
- Produces: Removes AICompanionSession and FoundationModels dependency usage

- [ ] **Step 1: Delete the AI folder**

```bash
rm -rf W8ASec/AI/
```

- [ ] **Step 2: Verify deletion**

```bash
ls W8ASec/ | grep -i ai
# Should show no AI folder
```

- [ ] **Step 3: Commit**

```bash
git add -u W8ASec/AI/
git commit -m "Remove AI folder (reflective questions only)"
```

---

## Task 3: Delete DiaryScheduler

**Files:**
- Delete: `W8ASec/Scheduling/DiaryScheduler.swift`
- Keep: `W8ASec/Scheduling/BreakScheduler.swift` (untouched)

**Interfaces:**
- Consumes: None (standalone scheduler)
- Produces: Removes DiaryScheduler class

- [ ] **Step 1: Delete DiaryScheduler.swift**

```bash
rm W8ASec/Scheduling/DiaryScheduler.swift
```

- [ ] **Step 2: Verify only BreakScheduler remains**

```bash
ls W8ASec/Scheduling/
# Should show only BreakScheduler.swift
```

- [ ] **Step 3: Commit**

```bash
git add -u W8ASec/Scheduling/DiaryScheduler.swift
git commit -m "Remove DiaryScheduler (diary reminders only)"
```

---

## Task 4: Delete Persistence diary files

**Files:**
- Delete: `W8ASec/Persistence/DiaryEntry.swift`
- Delete: `W8ASec/Persistence/DiaryStore.swift`

**Interfaces:**
- Consumes: None (diary data only)
- Produces: Removes DiaryEntry, DiaryStore, DiaryQuestion classes

- [ ] **Step 1: Delete both files**

```bash
rm W8ASec/Persistence/DiaryEntry.swift W8ASec/Persistence/DiaryStore.swift
```

- [ ] **Step 2: Verify Persistence folder is empty or break-only**

```bash
ls W8ASec/Persistence/
# Should be empty or contain only break-related files
```

- [ ] **Step 3: Commit**

```bash
git add -u W8ASec/Persistence/DiaryEntry.swift W8ASec/Persistence/DiaryStore.swift
git commit -m "Remove DiaryEntry and DiaryStore (diary persistence)"
```

---

## Task 5: Clean AppDelegate

**Files:**
- Modify: `W8ASec/AppDelegate.swift`

**Interfaces:**
- Consumes: BreakScheduler, BreakOverlayWindowController, SettingsWindowController (all remain)
- Produces: AppDelegate with diary properties and methods removed

- [ ] **Step 1: Review current state**

```bash
grep -n "diary\|Diary" W8ASec/AppDelegate.swift
# Lines to remove:
# 10: diaryScheduler property
# 12: diaryPanelWindowController property
# 22: diaryPanelWindowController init
# 28-30: diaryScheduler init
# 33: diaryScheduler?.start()
# 65: diaryScheduler?.stop()
# 71: diaryScheduler?.start()
# 74-98: setupMidnightExport() and exportTodaysDiary() methods
```

- [ ] **Step 2: Edit AppDelegate.swift**

Replace lines 10 and 12 (diary properties):

```swift
// DELETE THESE LINES:
var diaryScheduler: DiaryScheduler?
var diaryPanelWindowController: DiaryPanelWindowController?
```

Replace lines 18-37 (initialization, remove diary setup):

```swift
func applicationDidFinishLaunching(_ notification: Notification) {
    AppDelegate.shared = self

    breakOverlayWindowController = BreakOverlayWindowController()
    settingsWindowController = SettingsWindowController()

    breakScheduler = BreakScheduler { [weak self] in
        self?.breakOverlayWindowController?.show()
    }

    breakScheduler?.start()

    setupSleepWakeHandlers()
}
```

Replace lines 63-72 (sleep/wake handlers, remove diary):

```swift
private func handleMacWillSleep() {
    breakScheduler?.stop()
}

private func handleMacDidWake() {
    breakOverlayWindowController?.forceDismiss()
    breakScheduler?.start()
}
```

Delete lines 74-98 entirely (setupMidnightExport and exportTodaysDiary methods):

```swift
// DELETE:
// private func setupMidnightExport() { ... }
// private func checkAndExportAtMidnight() { ... }
// private func exportTodaysDiary() { ... }
// private var midnightExportTimer: Timer?  (line 16, also delete)
```

- [ ] **Step 3: Build and check for errors**

```bash
cd /Users/hananiah/Developer/W8ASec
xcodebuild -scheme W8ASec -configuration Debug 2>&1 | grep error
# Should show no errors about DiaryScheduler or missing imports
```

- [ ] **Step 4: Verify no diary references remain**

```bash
grep -i "diary" W8ASec/AppDelegate.swift
# Should return no results
```

- [ ] **Step 5: Commit**

```bash
git add W8ASec/AppDelegate.swift
git commit -m "Remove diary scheduler and midnight export from AppDelegate"
```

---

## Task 6: Clean W8ASecApp

**Files:**
- Modify: `W8ASec/W8ASecApp.swift`

**Interfaces:**
- Consumes: BreakScheduler (from AppDelegate.shared)
- Produces: MenuBarContentView with diary display and button removed

- [ ] **Step 1: Review current state**

```bash
grep -n "diary\|Diary" W8ASec/W8ASecApp.swift
# Lines to remove:
# 25: diaryDisplay state
# 29: diaryScheduler reference
# 52-60: diary countdown display
# 74-80: "Open Diary Now" button
```

- [ ] **Step 2: Edit W8ASecApp.swift - remove diaryDisplay state**

Replace line 25:

```swift
// DELETE:
@State private var diaryDisplay = "3h 0m"
```

- [ ] **Step 3: Edit W8ASecApp.swift - remove diaryScheduler reference**

In MenuBarContentView body, replace lines 28-29:

```swift
// BEFORE:
let breakScheduler = AppDelegate.shared?.breakScheduler
let diaryScheduler = AppDelegate.shared?.diaryScheduler

// AFTER:
let breakScheduler = AppDelegate.shared?.breakScheduler
```

- [ ] **Step 4: Edit W8ASecApp.swift - remove diary display section**

Delete lines 52-60 (diary countdown display):

```swift
// DELETE:
Label("Diary in \(diaryDisplay)", systemImage: "book")
    .font(.caption)
    .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
        if let scheduler = diaryScheduler {
            let hours = scheduler.secondsRemaining / 3600
            let minutes = (scheduler.secondsRemaining % 3600) / 60
            diaryDisplay = String(format: "%dh %dm", hours, minutes)
        }
    }
```

- [ ] **Step 5: Edit W8ASecApp.swift - remove "Open Diary Now" button**

Delete lines 74-80:

```swift
// DELETE:
Button(action: {
    AppDelegate.shared?.diaryScheduler?.fireNow()
}) {
    Label("Open Diary Now", systemImage: "book.fill")
        .foregroundColor(.primary)
}
.buttonStyle(.borderless)
```

The remaining buttons should be:
```swift
VStack(spacing: 8) {
    Button(action: {
        AppDelegate.shared?.breakScheduler?.fireNow()
    }) {
        Label("Skip Next Break", systemImage: "forward.fill")
            .foregroundColor(.primary)
    }
    .buttonStyle(.borderless)
}
.frame(maxWidth: .infinity, alignment: .leading)
```

- [ ] **Step 6: Build and check for errors**

```bash
cd /Users/hananiah/Developer/W8ASec
xcodebuild -scheme W8ASec -configuration Debug 2>&1 | grep error
# Should show no errors about DiaryScheduler
```

- [ ] **Step 7: Verify no diary references remain**

```bash
grep -i "diary" W8ASec/W8ASecApp.swift
# Should return no results
```

- [ ] **Step 8: Commit**

```bash
git add W8ASec/W8ASecApp.swift
git commit -m "Remove diary display and button from menu bar"
```

---

## Task 7: Clean Settings

**Files:**
- Modify: `W8ASec/Settings/SettingsView.swift`

**Interfaces:**
- Consumes: @AppStorage for breakEnabled, breakIntervalMinutes, breakDurationMinutes, forceBreakEnabled
- Produces: SettingsView with only break-related toggles and sections

- [ ] **Step 1: Review current state**

```bash
grep -n "@AppStorage\|diary\|Diary" W8ASec/Settings/SettingsView.swift
# Lines to remove:
# 6: diaryIntervalHours @AppStorage
# 9: diaryEnabled @AppStorage
# 10: appendOnlyMode @AppStorage
# 11: recordReflectiveQuestions @AppStorage
# 46-59: "Diary Check-in" section
# 61-82: "Diary Settings" section
```

- [ ] **Step 2: Edit SettingsView.swift - remove @AppStorage keys**

Delete lines 6, 9-11:

```swift
// DELETE:
@AppStorage("diaryIntervalHours") private var diaryIntervalHours: Int = 3
@AppStorage("diaryEnabled") private var diaryEnabled: Bool = true
@AppStorage("appendOnlyMode") private var appendOnlyMode: Bool = false
@AppStorage("recordReflectiveQuestions") private var recordReflectiveQuestions: Bool = true
```

After deletion, the storage properties should be:

```swift
@AppStorage("breakIntervalMinutes") private var breakIntervalMinutes: Int = 50
@AppStorage("breakDurationMinutes") private var breakDurationMinutes: Int = 5
@AppStorage("forceBreakEnabled") private var forceBreakEnabled: Bool = false
@AppStorage("breakEnabled") private var breakEnabled: Bool = true
@StateObject private var launchAtLoginManager = LaunchAtLoginManager()
```

- [ ] **Step 3: Edit SettingsView.swift - delete "Diary Check-in" section**

Delete lines 46-59:

```swift
// DELETE:
Section("Diary Check-in") {
    Toggle("Enable Diary Reminders", isOn: $diaryEnabled)

    if diaryEnabled {
        HStack {
            Text("Interval: \(diaryIntervalHours) hours")
            Spacer()
            Stepper("", value: $diaryIntervalHours, in: 1...12, step: 1)
                .onChange(of: diaryIntervalHours) { _, _ in
                    AppDelegate.shared?.diaryScheduler?.updateIntervalIfChanged()
                }
        }
    }
}
```

- [ ] **Step 4: Edit SettingsView.swift - delete "Diary Settings" section**

Delete lines 61-82 (now shifted after Step 3):

```swift
// DELETE:
Section("Diary Settings") {
    Toggle("Record Reflective Questions", isOn: $recordReflectiveQuestions)

    if recordReflectiveQuestions {
        Text("AI suggestions will be saved as part of your diary entry.")
            .font(.caption)
            .foregroundColor(.secondary)
    } else {
        Text("AI suggestions are shown for context but not recorded.")
            .font(.caption)
            .foregroundColor(.secondary)
    }

    Toggle("Append-Only Mode", isOn: $appendOnlyMode)
        .padding(.top, 8)

    if appendOnlyMode {
        Text("Add notes to past entries. Appendments appear separately with their date, but receive no AI suggestions.")
            .font(.caption)
            .foregroundColor(.secondary)
    }
}
```

The Form should now contain only:

```swift
Form {
    Section("Break Reminder") {
        Toggle("Enable Break Reminders", isOn: $breakEnabled)
        
        if breakEnabled {
            HStack {
                Text("Interval: \(breakIntervalMinutes) minutes")
                Spacer()
                Stepper("", value: $breakIntervalMinutes, in: 5...120, step: 5)
                    .onChange(of: breakIntervalMinutes) { _, _ in
                        AppDelegate.shared?.breakScheduler?.updateIntervalIfChanged()
                    }
            }

            HStack {
                Text("Duration: \(breakDurationMinutes) minute\(breakDurationMinutes == 1 ? "" : "s")")
                Spacer()
                Stepper("", value: $breakDurationMinutes, in: 1...30, step: 1)
            }

            Toggle("Force Break Mode", isOn: $forceBreakEnabled)
                .padding(.top, 8)

            if forceBreakEnabled {
                Text("Break cannot be skipped or closed. All keyboard shortcuts are blocked.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    Section("Startup") {
        Text("Launch at login works after App Store distribution")
            .font(.caption)
            .foregroundColor(.secondary)
    }
}
```

- [ ] **Step 5: Build and check for errors**

```bash
cd /Users/hananiah/Developer/W8ASec
xcodebuild -scheme W8ASec -configuration Debug 2>&1 | grep error
# Should show no errors about diary variables or references
```

- [ ] **Step 6: Verify no diary references remain**

```bash
grep -i "diary" W8ASec/Settings/SettingsView.swift
# Should return no results
```

- [ ] **Step 7: Commit**

```bash
git add W8ASec/Settings/SettingsView.swift
git commit -m "Remove diary-related toggles and sections from Settings"
```

---

## Task 8: Verify clean build and no dangling references

**Files:**
- Verify: All Swift source files compile
- Verify: No imports of deleted classes

**Interfaces:**
- Consumes: All modifications from Tasks 1-7
- Produces: Clean build, no compiler errors, no diary references

- [ ] **Step 1: Full clean build**

```bash
cd /Users/hananiah/Developer/W8ASec
xcodebuild clean -scheme W8ASec
xcodebuild build -scheme W8ASec -configuration Debug 2>&1
# Should show: "Build complete!" with no errors
```

- [ ] **Step 2: Search for any remaining diary references in source**

```bash
find W8ASec -name "*.swift" -type f | xargs grep -l -i "diary" 2>/dev/null
# Should return NO files (or only historical/comment references if any)
```

- [ ] **Step 3: Search for any imports of deleted classes**

```bash
find W8ASec -name "*.swift" -type f | xargs grep -E "import.*Diary|DiaryPanel|DiaryScheduler|AICompanion" 2>/dev/null
# Should return NO results
```

- [ ] **Step 4: Verify folder structure is clean**

```bash
ls -la W8ASec/
# Should show NO DiaryPanel/ or AI/ folders
# Should show: BreakOverlay/, Persistence/, Scheduling/, Settings/ (diary-free)
```

- [ ] **Step 5: Run the app to verify break system still works**

```bash
open W8ASec.xcodeproj
# Build and run in Xcode
# Verify:
# - Menu bar extra shows "Break in X:XX"
# - No "Diary" countdown shown
# - Settings has only "Break Reminder" and "Startup" sections
# - Break reminder fires at configured interval
```

- [ ] **Step 6: Final commit**

```bash
git log --oneline -8
# Verify you see all 8 tasks committed
# Should show:
# - Remove diary feature verification commit
# - Remove diary-related toggles commit
# - Remove diary display commit
# - Remove diary scheduler commit
# - Remove persistence commit
# - Remove AI folder commit
# - Remove DiaryPanel folder commit
```

---

## Verification Checklist

After all tasks complete:

- [ ] App builds with no compiler errors
- [ ] No import errors for DiaryPanel, DiaryScheduler, DiaryStore, AICompanionSession
- [ ] Break reminder system works (fires on schedule, overlay displays, force break works)
- [ ] Settings UI shows only break-related options
- [ ] Menu bar extra shows only break countdown (no diary countdown)
- [ ] No "Open Diary Now" button in menu bar
- [ ] All diary removal commits present in git history
- [ ] `grep -r "diary" W8ASec/` returns no Swift code results
- [ ] Git history preserved (can recover diary code if needed later)
