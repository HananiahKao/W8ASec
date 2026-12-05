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

    var body: some View {
        VStack(spacing: 0) {
            if let calendarErrorMessage {
                Text(calendarErrorMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(6)
                    .frame(maxWidth: .infinity)
                    .background(Color.yellow.opacity(0.2))
            }

            HSplitView {
                TimeGridView(planManager: planManager, defaultModeStore: defaultModeStore)
                    .frame(minWidth: 320)
                UnplacedReminderListView(planManager: planManager, reminderProvider: reminderProvider)
                    .frame(minWidth: 220)
            }

            HStack {
                Spacer()
                Button("Commit Plan") {
                    planManager.commit()
                }
                .padding(8)
            }
        }
        .task {
            await syncCalendarEvents(allowRetry: true)
        }
    }

    private func syncCalendarEvents(allowRetry: Bool) async {
        let calendarProvider = calendarProviderFactory.active()
        do {
            let events = try await calendarProvider.fetchTodayEvents()
            planManager.syncCalendarEvents(events, defaultModeStore: defaultModeStore)
            calendarErrorMessage = nil
        } catch ScheduleProviderError.accessDenied {
            guard allowRetry else {
                calendarErrorMessage = accessDeniedMessage(for: calendarProvider)
                return
            }
            let granted = await calendarProvider.requestAccess()
            if granted {
                await syncCalendarEvents(allowRetry: false)
            } else {
                calendarErrorMessage = accessDeniedMessage(for: calendarProvider)
            }
        } catch ScheduleProviderError.networkFailure {
            calendarErrorMessage = "Couldn't reach Google Calendar, try again"
        } catch {
            calendarErrorMessage = "Couldn't load calendar events"
        }
    }

    private func accessDeniedMessage(for provider: CalendarProvider) -> String {
        if provider.providerID == "google" {
            return "Calendar access needed — reconnect Google Calendar"
        }
        return "Calendar access needed"
    }
}
