# Daily Plan: draft/commit editing, popover block editor, and undo

## Intent and why

The daily planner (`DailyPlannerView` / `TimeGridView`) lets the user lay
out blocking/allowed time blocks for the day, synced from calendar events
and reminders. Today every edit (add, move, resize, delete, drag a
reminder in) writes straight into `DailyPlanManager`'s live, persisted
plan — the same plan `DailyPlanScheduler` reads every ~20s to decide
whether to shield the screen. Since blocking has no skip affordance by
design (`BlockDetailOverlayView`), an edit made mid-planning can trigger
a real, inescapable shield before the user ever meant to commit to
anything, forcing them to quit the app to get out. This has already
happened during testing.

The user wants planning to be undoable in two different senses that
must not be conflated:

- **Session-scoped drafting**: nothing done while the planner window is
  open can affect the live, enforced plan until the user explicitly
  commits. Closing the window with unsaved changes should prompt the
  same "do you want to save the changes you made?" confirmation any
  ordinary document editor gives, not silently discard or silently keep.
- **Mistake recovery inside a block edit**: once you're editing a single
  block's fields (title/time/mode), changes should apply live — the way
  Apple Calendar and Google Calendar both already work, confirmed by the
  user testing both — with Cmd+Z as the safety net, not a per-field
  Save/Cancel step.

## Goals

- Block edits made during a planning session can never trigger live
  enforcement until the user explicitly clicks **Commit Plan**.
- Closing the planner with an uncommitted draft that differs from the
  live plan prompts a standard discard-confirmation; closing with no
  changes is silent.
- A block's editor is a `.popover` anchored to the block (matching
  Apple's own HIG example: *"a calendar event popover makes it easy for
  people to change the date or time of an event"*), not a `.sheet`.
- Inside that popover, every field (title, start, end, mode) applies
  live to the draft, with no Save button. Delete is a plain, clearly
  destructive (red) button, separated from other controls — not behind
  a warning dialog (HIG: *"Avoid using a popover to show a warning"*).
- Every draft mutation (add/update/remove, including deletes) is
  undoable via the standard Cmd+Z / Edit menu undo, per HIG: *"Provide
  undo and redo buttons only when necessary... Place undo and redo
  commands in the Edit menu and support the standard keyboard
  shortcuts."* No dedicated on-screen Undo button.
- Mode naming is settled: `TimeBlock.Mode` is `{blocking, allowed}` (already
  shipped). Every mode picker reads "Allowed", never "Free Time" — "Free
  Time" remains a valid block title / button name, since it names a
  thing (an event), not a state.
- Calendar sync (`DailyPlannerView.syncCalendarEvents` ->
  `DailyPlanManager.syncCalendarEvents`) writes into the draft, not the
  live plan, same as every other mutation in this design.
- The gap-filler overlay's "Mark as Free Time" one-click action is
  replaced by an "Open Planner" button that opens the real planner (see
  Decided design) instead of writing to the live plan directly. This
  also removes the gap-filler as a second, concurrent writer to the live
  plan, which is what made "commit is a blind swap" a real risk — see
  Approaches/Open questions on why the blind swap is kept anyway.

## Non-goals / anti-goals

- No multi-day undo history, and no undo state persisted across app
  restarts or across days — undo is scoped to one open planner session.
- No reintroducing a three-way blocking/allowed/freeTime split.
- No confirmation dialog for ordinary field edits inside the popover —
  only for discarding an entire draft session on close.
- Not touching "Skip Next Break" — confirmed legacy/out of scope by the
  user.
- Anti-goal: a design where "discard" and "Cmd+Z mistake recovery" share
  one mechanism in a way that makes either one unpredictable (see
  Approaches, option C).

## Constraints

- Native macOS SwiftUI/AppKit app (W8ASec). Popover/sheet/undo behavior
  should follow Apple HIG (fetched directly from
  `developer.apple.com/design/human-interface-guidelines/{undo-and-redo,popovers,sheets}.md`
  this session; quotes above are from those pages).
- `DailyPlanManager` (`W8ASec/DailyPlan/Models/DailyPlanManager.swift`) is
  the single source of truth, persisted to
  `DailyPlanStore.defaultFileURL`. `DailyPlanScheduler.evaluateNow`
  reads `plan.committed` and `block(covering:)` on a 20s timer.
- Two call sites reuse the same `DailyPlannerView`/`TimeGridView`:
  - `DailyPlanOverlayWindowController`, a borderless full-screen
    shielding window, shown only for `DailyPlanScheduler.Status
    .unplannedDay` (i.e. `plan.committed == false`). No window chrome,
    no close button.
  - `DailyPlanWindowController` ("Edit Today's Plan" from the menu bar),
    an ordinary titled/closable/resizable window, open on demand at any
    time, including when the day is already committed.
- `dailyPlan.json`'s existing persisted format must keep working,
  including the `Mode` back-compat decoding already shipped (`allowed`
  and the legacy `freeTime` raw value both decode to `.allowed`).

## Approaches considered

**A. In-place editing gated by a separate "isDrafting" flag.** Keep
mutating `DailyPlanManager.plan` directly, snapshot it on open, restore
the snapshot on discard, and gate `DailyPlanScheduler` off a flag
instead of `committed`. Cheapest to write, but the scheduler's timer can
fire mid-edit and read a half-edited live plan before a discard-restore
happens — a race that's exactly the bug we're trying to kill. Rejected.

**B. Scratch-copy draft, swap-on-commit.** The planner view holds its own
in-memory `DailyPlan` (seeded from a snapshot of the live plan when the
window opens). Every add/update/remove/drag operation mutates only that
copy — `DailyPlanManager`'s live plan is never touched until commit.
"Commit Plan" replaces the live plan with the draft in one write and
closes the window; closing without committing just drops the in-memory
copy, no restore needed because the live plan was never touched. Clean,
has no race window, and composes trivially with per-field undo (Cmd+Z
only ever has to undo draft mutations, which are session-local by
construction).

**C. One NSUndoManager stack doing both jobs.** Register every draft
mutation as an undo command; "discard on close" = undo everything issued
this session; "commit" = clear the stack and persist. Reuses one
mechanism for two different jobs, but conflates "discard my whole
session" with "fix my last mistake" — e.g. it's unclear what should
happen to the undo stack if the user commits, keeps editing, then wants
to undo past the commit point. Rejected as needlessly fragile for the
gain of not writing a second, simpler structure.

**Picked: B.** Scratch-copy plan with swap-on-commit, and a plain
`UndoManager` (SwiftUI's `@Environment(\.undoManager)`) scoped to that
scratch copy for Cmd+Z, independent of the discard/commit decision.

## Decided design

- **Opening the planner** (either call site) seeds a local draft — a
  plain `DailyPlan` value copied from the current live plan — that the
  view edits from then on. The live `DailyPlanManager` is not written to
  again until commit.
- **All block mutations** inside the planner (tap-to-edit, the `+`
  button, dragging a reminder in, deleting) operate on the draft only.
- **Commit Plan**: replace the live plan's blocks with the draft's,
  `committed = true`, persist, and close the window. The window closing
  *is* the visual confirmation the user asked for — no separate toast.
- **Closing without committing**: if the draft differs from the live
  plan, show the standard macOS "Do you want to save the changes you
  made?" alert (Save / Cancel / Don't Save — Save means commit, Don't
  Save discards the draft and closes, Cancel keeps editing). If the
  draft is identical to the live plan, close silently.
- **The full-screen overlay context is a special case, but only for
  `.unplannedDay`**: when `committed == false` the overlay has no window
  chrome and nothing to "close" independent of committing — Commit Plan
  stays its only exit. That rule does *not* extend to `.gap` (see "Open
  Planner" below) — a gap happens on an already-committed day, so
  opening the planner there is a voluntary re-edit, not the forced
  first-plan flow, and must be closable without committing. The
  discard-confirmation flow above covers both that case and the
  free-standing "Edit Today's Plan" window.
- **"Open Planner" replaces the gap-filler's "Mark as Free Time" quick
  action.** Today `GapFillerOverlayView.onMarkFreeTime` writes straight
  into the live plan from inside the forced full-screen overlay — the
  thing this whole design is trying to stop happening anywhere else.
  Instead, a `.gap` status shows an "Open Planner" button that opens the
  *same* planner used by "Edit Today's Plan" (`DailyPlanWindowController`,
  an ordinary titled/closable window), seeded with a draft, so deciding
  what to do with a gap goes through the normal draft/commit + undo flow
  instead of a direct live write. The gap-filler's full-screen overlay
  stays visible and shielding behind it — this is not a transition of
  the overlay's own content, it's a second window layered on top, same
  as tapping "Edit Today's Plan" from the menu bar would be if something
  else were already shielding the screen. Technically: the overlay
  window sits at `CGShieldingWindowLevel() - 1`, far above where an
  ordinary window lives, so the planner window must be raised above it —
  add it as a child window of the overlay
  (`overlayWindow.addChildWindow(plannerWindow, ordered: .above)`) rather
  than hand-picking a window level, so it's always correctly stacked and
  closes/hides with the overlay automatically. Closing this window
  follows the same discard-confirmation rule as "Edit Today's Plan":
  silent if the draft matches the live plan, confirm if it doesn't.
- **Block editor becomes a `.popover`**, anchored to the tapped block
  (or the `+` button for a new one), replacing today's `.sheet`-based
  `TimeBlockEditSheet`. Every field is live against the draft block —
  title/start/end/mode changes apply immediately, no Save button.
  Delete stays a plain red button, visually separated (e.g. a
  `Divider()`) from the rest of the popover so it isn't a stray click
  away from anything else — but not gated behind a confirmation dialog
  (HIG explicitly discourages popovers-as-warnings).
- **Undo**: `@Environment(\.undoManager)` inside the popover/grid,
  registering an undo action for every draft mutation (add/update/remove,
  including delete). Cmd+Z and the Edit menu work without a dedicated
  on-screen Undo button, per HIG. Scoped to the current draft session —
  it does not need to survive commit or a closed window.
- **Mode naming**: no further change needed — `TimeBlock.Mode` is
  `{blocking, allowed}`, every picker already reads "Allowed", block
  titles/buttons can keep saying "Free Time".

## Open questions (not blocking this design)

- **Does "Add a block" fold into "Open Planner" too?** The gap-filler
  currently has two quick actions — "Mark as Free Time" (replaced, see
  above) and "Add a block" (a small sheet for a one-off block). Since
  the full planner's own `+` button already adds a block with full
  context, "Add a block" could be dropped in favor of always routing
  through "Open Planner" — or kept as a separate fast path alongside it
  for the case where the user already knows exactly what they want to
  add and doesn't need the full day in view. Pending the user's answer;
  default to folding it in (one button, less surface area) if no
  preference is given.

## What's left to the builder

- Exact representation of the draft (`@State var draftPlan: DailyPlan`
  plus free functions vs. a small throwaway manager type) — whichever
  is less code, there's no behavioral difference.
- `UndoManager` plumbing specifics for a SwiftUI popover/grid hosted
  inside an `NSHostingView`/`NSHostingController` — use
  `@Environment(\.undoManager)` if it's reachable in both the
  full-screen overlay and the normal window; fall back to a manually
  constructed `UndoManager` passed down via `.environment(\.undoManager:)`
  if the hosting window doesn't vend one automatically (the borderless
  overlay window in particular may not).
- Popover anchoring mechanics (`.popover(isPresented:attachmentAnchor:)`
  vs. anchoring to the tapped block's own frame) — pick whichever reads
  cleanest against `blockRectangle`'s existing layout.
- The "Edit Today's Plan" window's standard discard alert copy can reuse
  AppKit's default `NSSavePanel`-style wording; no need to hand-write
  custom copy.
- `addChildWindow` mechanics for the gap-triggered planner window:
  removing it as a child window (`removeChildWindow`) on close so it
  doesn't outlive or re-parent incorrectly if the overlay itself is
  torn down first (e.g. the gap resolves on its own while the planner
  is still open).
