//
//  W8ASecApp.swift
//  W8ASec
//
//  Created by Hananiah on 2026/7/6.
//

import SwiftUI
import Combine

@main
struct W8ASecApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("W8ASec", systemImage: "clock") {
            MenuBarContentView()
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarContentView: View {
    @State private var breakDisplay = "5:00"

    var body: some View {
        let breakScheduler = AppDelegate.shared?.breakScheduler

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("W8ASec")
                    .font(.headline)
                Spacer()
            }
            .padding(.bottom, 8)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Label("Break in \(breakDisplay)", systemImage: "clock")
                    .font(.caption)
                    .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
                        if let scheduler = breakScheduler {
                            let minutes = scheduler.secondsRemaining / 60
                            let seconds = scheduler.secondsRemaining % 60
                            breakDisplay = String(format: "%d:%02d", minutes, seconds)
                        }
                    }
            }

            Divider()

            VStack(spacing: 8) {
                Button(action: {
                    AppDelegate.shared?.breakScheduler?.fireNow()
                }) {
                    Label("Skip Next Break", systemImage: "forward.fill")
                        .foregroundColor(.primary)
                }
                .buttonStyle(.borderless)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            Button(action: {
                AppDelegate.shared?.dailyPlanWindowController?.show()
            }) {
                Label("Edit Today's Plan", systemImage: "calendar")
                    .foregroundColor(.primary)
            }
            .buttonStyle(.borderless)

            Button(action: {
                AppDelegate.shared?.settingsWindowController?.show()
            }) {
                Label("Settings", systemImage: "gear")
                    .foregroundColor(.primary)
            }
            .buttonStyle(.borderless)
        }
        .padding()
        .frame(width: 240)
    }
}

