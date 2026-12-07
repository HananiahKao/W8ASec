import SwiftUI

/// Pane B of the daily planner: reminders due this week that haven't yet been placed onto the
/// grid (dragged into a `TimeBlock`). Each row reports its drag via `dragState` (see
/// `PlannerDragState`'s doc comment for why this is a plain `DragGesture` rather than SwiftUI's
/// native `.draggable`); `onDrop` fires once, when the drag ends over the grid.
struct UnplacedReminderListView: View {
    @ObservedObject var draft: DailyPlanDraft
    let reminderProvider: ReminderProvider
    let defaultModeStore: CalendarDefaultModeStore
    @ObservedObject var dragState: PlannerDragState
    let onDrop: (ScheduleItem) -> Void

    @State private var reminders: [ScheduleItem] = []
    /// Set when Reminders access isn't granted. Access is only requested from an explicit button
    /// tap — never automatically on appear — because this view may be hosted in the
    /// shielding-level overlay, where an auto-triggered permission alert can render behind the
    /// shield (same rule as `CalendarProviderSettingsView`).
    @State private var accessDenied = false
    @State private var isRequestingAccess = false
    @State private var loadError: String?

    private var placedIdentifiers: Set<String> {
        Set(draft.plan.blocks.compactMap(\.sourceItemIdentifier))
    }

    private var unplacedReminders: [ScheduleItem] {
        reminders.filter { !placedIdentifiers.contains($0.id) }
    }

    var body: some View {
        VStack {
            if accessDenied {
                ContentUnavailableMessage(title: "Reminders access needed")
                Button("Grant Reminders Access") {
                    Task { await requestRemindersAccess() }
                }
                .disabled(isRequestingAccess)
                .padding(.bottom)
            } else if let loadError {
                ContentUnavailableMessage(title: loadError)
            } else if unplacedReminders.isEmpty {
                ContentUnavailableMessage(title: "No unplaced reminders")
            } else {
                // Plain scrollable rows, not `List`: macOS SwiftUI's `List` has had reliability
                // issues recognizing a row's `.draggable()` payload as an actual drag session —
                // a row looked draggable but drops never registered. A non-List container doesn't
                // have that selection/row machinery in the way.
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(unplacedReminders) { item in
                            Text(item.title)
                                .padding(.vertical, 6)
                                .padding(.horizontal, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                                .opacity(dragState.draggingItem?.id == item.id ? 0.3 : 1)
                                // If this row disappears mid-drag (reminders reload while the
                                // user is dragging one of them), SwiftUI cancels the gesture
                                // without ever calling `.onEnded` — nothing would otherwise clear
                                // `dragState`, leaving the floating preview on screen and this
                                // identity dimmed indefinitely.
                                .onDisappear {
                                    if dragState.draggingItem?.id == item.id {
                                        dragState.draggingItem = nil
                                    }
                                }
                                .gesture(
                                    DragGesture(minimumDistance: 10, coordinateSpace: .global)
                                        .onChanged { value in
                                            dragState.draggingItem = item
                                            dragState.location = value.location
                                        }
                                        .onEnded { value in
                                            dragState.location = value.location
                                            if dragState.isOverGrid {
                                                onDrop(item)
                                            }
                                            dragState.draggingItem = nil
                                        }
                                )
                            Divider()
                        }
                    }
                }
            }
        }
        .task {
            await loadReminders()
        }
    }

    /// Never prompts: `fetchReminders` checks the current authorization status first and throws
    /// `.accessDenied` without prompting if it isn't granted.
    private func loadReminders() async {
        let dueBy = Calendar.current.dateInterval(of: .weekOfYear, for: Date())!.end
        do {
            reminders = try await reminderProvider.fetchReminders(dueBy: dueBy)
            accessDenied = false
            loadError = nil
        } catch ScheduleProviderError.accessDenied {
            accessDenied = true
        } catch {
            accessDenied = false
            loadError = "Couldn't load reminders"
        }
    }

    /// Explicit, user-initiated only.
    private func requestRemindersAccess() async {
        isRequestingAccess = true
        defer { isRequestingAccess = false }
        if await reminderProvider.requestAccess() {
            await loadReminders()
        } else {
            accessDenied = true
        }
    }
}

/// Minimal inline placeholder — avoids a hard dependency on `ContentUnavailableView`'s
/// macOS-version gating while keeping call sites simple.
private struct ContentUnavailableMessage: View {
    let title: String

    var body: some View {
        VStack {
            Spacer()
            Text(title)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding()
            Spacer()
        }
    }
}
