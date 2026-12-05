import SwiftUI

struct SettingsView: View {
    @AppStorage("breakIntervalMinutes") private var breakIntervalMinutes: Int = 50
    @AppStorage("breakDurationMinutes") private var breakDurationMinutes: Int = 5
    @AppStorage("forceBreakEnabled") private var forceBreakEnabled: Bool = false
    @AppStorage("breakEnabled") private var breakEnabled: Bool = true
    @StateObject private var launchAtLoginManager = LaunchAtLoginManager()

    var body: some View {
        NavigationStack {
            Form {
                Section("Break Appearance") {
                    NavigationLink(destination: BreakCustomizationSettingsView()) {
                        Label("Customize Break Overlay", systemImage: "paintbrush")
                    }
                }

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

                Section("Daily Plan") {
                    NavigationLink(destination: CalendarProviderSettingsView(
                        calendarProviderFactory: AppDelegate.shared?.calendarProviderFactory,
                        googleOAuthClient: AppDelegate.shared?.googleOAuthClient
                    )) {
                        Label("Calendar & Defaults", systemImage: "calendar")
                    }
                }

                Section("Startup") {
                    Text("Launch at login works after App Store distribution")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .formStyle(.grouped)
            .padding()
        }
    }
}

#Preview {
    SettingsView()
}
