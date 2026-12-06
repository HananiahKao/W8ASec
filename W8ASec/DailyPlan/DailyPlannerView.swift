import SwiftUI

/// Two-pane planner: Pane A (`TimeGridView`) shows today auto-synced from the active calendar
/// provider plus any manual/placed blocks; Pane B (`UnplacedReminderListView`) lists this week's
/// unplaced reminders, draggable onto Pane A. Used by both the forced overlay (Task 11) and the
/// non-forced edit window (Task 12/13), so it owns no window chrome of its own.
struct DailyPlannerView: View {
    @ObservedObject var planManager: DailyPlanManager
    let calendarProviderFactory: CalendarProviderFactory
    var reminderProvider: ReminderProvider = EventKitReminderProvider()
    var defaultModeStore: CalendarDefaultModeStore = CalendarDefaultModeStore()

    @State private var calendarErrorMessage: String?
    /// Set when the active provider reports no access/connection. Access is then only requested
    /// from an explicit button tap — never automatically on appear — because this view may be
    /// hosted in the shielding-level overlay, where an auto-triggered permission alert or Google
    /// consent sheet can render behind the shield (same rule as `CalendarProviderSettingsView`).
    @State private var needsCalendarAccess = false
    @State private var isRequestingAccess = false

    var body: some View {
        VStack(spacing: 0) {
            if let calendarErrorMessage {
                HStack(spacing: 8) {
                    Text(calendarErrorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if needsCalendarAccess {
                        Button(accessButtonTitle) {
                            Task { await requestCalendarAccess() }
                        }
                        .controlSize(.small)
                        .disabled(isRequestingAccess)
                    }
                }
                .padding(6)
                .frame(maxWidth: .infinity)
                .background(Color.yellow.opacity(0.2))
            }

            HSplitView {
                TimeGridView(planManager: planManager, defaultModeStore: defaultModeStore)
                    .frame(minWidth: 320)
                UnplacedReminderListView(planManager: planManager, reminderProvider: reminderProvider, defaultModeStore: defaultModeStore)
                    .frame(minWidth: 220)
            }

            HStack {
                Spacer()
                Button("Commit Plan") {
                    planManager.commit()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .help("Commit Plan (⌘↩)")
                .padding(8)
            }
        }
        .task {
            await syncCalendarEvents()
        }
    }

    /// Fetching never prompts: each provider's `fetchTodayEvents()` first checks the current
    /// authorization/connection state and throws `.accessDenied` without prompting if it's missing.
    private func syncCalendarEvents() async {
        let calendarProvider = calendarProviderFactory.active()
        do {
            let events = try await calendarProvider.fetchTodayEvents()
            planManager.syncCalendarEvents(events, defaultModeStore: defaultModeStore)
            calendarErrorMessage = nil
            needsCalendarAccess = false
        } catch ScheduleProviderError.accessDenied {
            calendarErrorMessage = accessDeniedMessage(for: calendarProvider)
            needsCalendarAccess = true
        } catch ScheduleProviderError.networkFailure {
            calendarErrorMessage = "Couldn't reach Google Calendar, try again"
            needsCalendarAccess = false
        } catch {
            needsCalendarAccess = false
            calendarErrorMessage = "Couldn't load calendar events"
        }
    }

    /// Explicit, user-initiated only.
    private func requestCalendarAccess() async {
        isRequestingAccess = true
        defer { isRequestingAccess = false }
        let calendarProvider = calendarProviderFactory.active()
        if await calendarProvider.requestAccess() {
            await syncCalendarEvents()
        } else {
            calendarErrorMessage = accessDeniedMessage(for: calendarProvider)
            needsCalendarAccess = true
        }
    }

    private var accessButtonTitle: String {
        calendarProviderFactory.activeProviderID == "google" ? "Connect Google Calendar" : "Grant Access"
    }

    private func accessDeniedMessage(for provider: CalendarProvider) -> String {
        if provider.providerID == "google" {
            return "Calendar access needed — reconnect Google Calendar"
        }
        return "Calendar access needed"
    }
}
