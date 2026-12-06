import SwiftUI

/// Pane B of the daily planner: reminders due this week that haven't yet been placed onto the
/// grid (dragged into a `TimeBlock`). Each row is draggable as a `ScheduleItemTransfer`.
struct UnplacedReminderListView: View {
    @ObservedObject var planManager: DailyPlanManager
    let reminderProvider: ReminderProvider
    let defaultModeStore: CalendarDefaultModeStore

    @State private var reminders: [ScheduleItem] = []
    /// Set when Reminders access isn't granted. Access is only requested from an explicit button
    /// tap — never automatically on appear — because this view may be hosted in the
    /// shielding-level overlay, where an auto-triggered permission alert can render behind the
    /// shield (same rule as `CalendarProviderSettingsView`).
    @State private var accessDenied = false
    @State private var isRequestingAccess = false
    @State private var loadError: String?

    private var placedIdentifiers: Set<String> {
        Set(planManager.plan.blocks.compactMap(\.sourceItemIdentifier))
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
                                .draggable(ScheduleItemTransfer(item)) {
                                    // Matches `blockRectangle`'s own styling so the preview looks
                                    // like the block it's about to become, in the mode it'll
                                    // actually be dropped with.
                                    let mode = defaultModeStore.defaultMode(for: item.calendarIdentifier)
                                    Text(item.title)
                                        .font(.caption)
                                        .lineLimit(1)
                                        .padding(4)
                                        .frame(width: 160, alignment: .leading)
                                        .background(mode.color.opacity(0.3))
                                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(mode.color, lineWidth: 1))
                                }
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
