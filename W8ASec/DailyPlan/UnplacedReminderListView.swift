import SwiftUI

/// Pane B of the daily planner: reminders due this week that haven't yet been placed onto the
/// grid (dragged into a `TimeBlock`). Each row is draggable as a `ScheduleItemTransfer`.
struct UnplacedReminderListView: View {
    @ObservedObject var planManager: DailyPlanManager
    let reminderProvider: ReminderProvider

    @State private var reminders: [ScheduleItem] = []
    @State private var accessDenied = false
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
            } else if let loadError {
                ContentUnavailableMessage(title: loadError)
            } else if unplacedReminders.isEmpty {
                ContentUnavailableMessage(title: "No unplaced reminders")
            } else {
                List(unplacedReminders) { item in
                    Text(item.title)
                        .draggable(ScheduleItemTransfer(item))
                }
            }
        }
        .task {
            await loadReminders(allowRetry: true)
        }
    }

    private func loadReminders(allowRetry: Bool) async {
        let dueBy = Calendar.current.dateInterval(of: .weekOfYear, for: Date())!.end
        do {
            reminders = try await reminderProvider.fetchReminders(dueBy: dueBy)
            accessDenied = false
            loadError = nil
        } catch ScheduleProviderError.accessDenied {
            guard allowRetry else {
                accessDenied = true
                return
            }
            let granted = await reminderProvider.requestAccess()
            if granted {
                await loadReminders(allowRetry: false)
            } else {
                accessDenied = true
            }
        } catch {
            loadError = "Couldn't load reminders"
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
