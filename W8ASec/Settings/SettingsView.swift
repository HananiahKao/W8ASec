import SwiftUI

struct SettingsView: View {
    @AppStorage("breakIntervalMinutes") private var breakIntervalMinutes: Int = 50
    @AppStorage("diaryIntervalHours") private var diaryIntervalHours: Int = 3
    @StateObject private var launchAtLoginManager = LaunchAtLoginManager()

    var body: some View {
        Form {
            Section("Break Reminder") {
                HStack {
                    Text("Interval: \(breakIntervalMinutes) minutes")
                    Spacer()
                    Stepper("", value: $breakIntervalMinutes, in: 5...120, step: 5)
                }
            }

            Section("Diary Check-in") {
                HStack {
                    Text("Interval: \(diaryIntervalHours) hours")
                    Spacer()
                    Stepper("", value: $diaryIntervalHours, in: 1...12, step: 1)
                }
            }

            Section("Startup") {
                Toggle("Launch at login", isOn: $launchAtLoginManager.isEnabled)
                    .onChange(of: launchAtLoginManager.isEnabled) { _, newValue in
                        launchAtLoginManager.isEnabled = newValue
                        launchAtLoginManager.toggle()
                    }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

#Preview {
    SettingsView()
}
