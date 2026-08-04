# Diary Feature Removal Design

**Date:** 2026-08-04  
**Status:** Approved  
**Scope:** Remove diary feature; refocus app as pure break reminder tool

## Overview

W8ASec's core purpose is to be a **break reminder that helps you step away and rest**. The diary feature (journaling, reflective questions, append-only mode) is out of scope and introduces unnecessary complexity and bugs (e.g., diary reminders toggle not being respected). This spec describes the clean removal of all diary-related code, UI, and persistence.

## Current State

The diary feature is woven through multiple parts of the codebase:

- **DiaryPanel/** — complete UI layer (DiaryPanelView, DiaryEditorView, AICompanionView, DiarySidebarView, navigation state, exporter)
- **Scheduling/** — DiaryScheduler that manages check-in reminders and respects `diaryEnabled` toggle
- **Persistence/** — diary data queries and CRUD operations
- **Settings/** — diary configuration toggles (diaryEnabled, diaryIntervalHours, recordReflectiveQuestions, appendOnlyMode)
- **AppDelegate.swift** — diary scheduler initialization and lifecycle management
- **W8ASecApp.swift** — diary navigation state and window management
- **@AppStorage keys** — diary-related user defaults (diaryEnabled, diaryIntervalHours, recordReflectiveQuestions, appendOnlyMode)

## Removals

### 1. Delete DiaryPanel/ folder
Remove the entire folder including:
- `DiaryPanelView.swift`
- `DiaryPanelWindowController.swift`
- `DiaryEditorView.swift`
- `AICompanionView.swift`
- `DiarySidebarView.swift`
- `DiaryNavigationState.swift`
- `DiaryExporter.swift`

### 2. Remove from Scheduling/
- Delete DiaryScheduler (if exists as separate class)
- Remove diary scheduler initialization from any manager/coordinator
- Remove diary reminder triggering logic

### 3. Remove from Persistence/
- Delete all diary-related query methods (fetch entries, save entry, delete entry, export, etc.)
- Keep schema if stored in Core Data (Git preserves history if needed later)

### 4. Update AppDelegate.swift
- Remove `diaryScheduler` property
- Remove diary scheduler initialization in `applicationDidFinishLaunching(_:)`
- Remove any diary window management code

### 5. Update W8ASecApp.swift
- Remove diary navigation state
- Remove diary window references
- Simplify to break reminder only

### 6. Update Settings/SettingsView.swift
- Remove "Diary Check-in" section
- Remove "Diary Settings" section
- Remove toggles: `diaryEnabled`, `diaryIntervalHours`, `recordReflectiveQuestions`, `appendOnlyMode`

### 7. Remove @AppStorage keys
- `diaryEnabled`
- `diaryIntervalHours`
- `recordReflectiveQuestions`
- `appendOnlyMode`

### 8. Remove AI/ folder
The AI/ folder contains `AICompanionSession.swift`, which generates reflective questions as you type diary entries using Apple Intelligence. It has no other use in a break-reminder-only app, so delete it entirely.

## What Stays

- **BreakOverlay/** — untouched
- **Scheduling/** (break-only) — untouched
- **Persistence/** (break-only) — untouched
- **Settings/** (break-only) — cleaned
- **AppDelegate** (break-only) — cleaned
- Break reminder scheduling, UI, and all related functionality

## Outcome

After removal:
- Cleaner, more focused codebase
- No confusing settings for disabled features
- No diary reminder bug (toggle bug is solved by deletion)
- Faster app startup (no diary scheduler)
- Clearer mental model: W8ASec = break reminder, period

## Verification Steps

1. App builds with no compiler errors
2. Break reminder system works as before (all tests pass)
3. Settings UI shows only break-related options
4. No dangling imports or references to removed diary classes
5. No diary reminders trigger
6. Git history preserved (all removed code recoverable)

## Future Considerations

- If well-being reflection becomes desirable later, it can be re-added as a separate feature
- Diary removal does not preclude future phases like "break follow-up questions" or "mood tracking" — only removes the journaling/diary piece
