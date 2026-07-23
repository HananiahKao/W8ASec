import SwiftUI

struct SettingsView: View {
    @AppStorage("breakIntervalMinutes") private var breakIntervalMinutes: Int = 50
    @AppStorage("breakDurationMinutes") private var breakDurationMinutes: Int = 5
    @AppStorage("diaryIntervalHours") private var diaryIntervalHours: Int = 3
    @AppStorage("forceBreakEnabled") private var forceBreakEnabled: Bool = false
    @AppStorage("breakEnabled") private var breakEnabled: Bool = true
    @AppStorage("diaryEnabled") private var diaryEnabled: Bool = true
    @AppStorage("appendOnlyMode") private var appendOnlyMode: Bool = false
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
                Toggle("Append-Only Mode", isOn: $appendOnlyMode)

                if appendOnlyMode {
                    Text("Past entries cannot be edited. Only new reflective questions can be added. Creates an immutable diary record.")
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
