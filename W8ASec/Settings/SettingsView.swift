import SwiftUI

struct SettingsView: View {
    @AppStorage("breakIntervalMinutes") private var breakIntervalMinutes: Int = 50
    @AppStorage("breakDurationMinutes") private var breakDurationMinutes: Int = 5
    @AppStorage("diaryIntervalHours") private var diaryIntervalHours: Int = 3
    @AppStorage("forceBreakEnabled") private var forceBreakEnabled: Bool = false
    @AppStorage("breakEnabled") private var breakEnabled: Bool = true
    @AppStorage("diaryEnabled") private var diaryEnabled: Bool = true
    @AppStorage("appendOnlyMode") private var appendOnlyMode: Bool = false
    @AppStorage("recordReflectiveQuestions") private var recordReflectiveQuestions: Bool = true
    @StateObject private var launchAtLoginManager = LaunchAtLoginManager()

    var body: some View {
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

#Preview {
    SettingsView()
}
