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
    @State private var diaryDisplay = "3h 0m"

    var body: some View {
        let breakScheduler = AppDelegate.shared?.breakScheduler
        let diaryScheduler = AppDelegate.shared?.diaryScheduler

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

                Label("Diary in \(diaryDisplay)", systemImage: "book")
                    .font(.caption)
                    .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
                        if let scheduler = diaryScheduler {
                            let hours = scheduler.secondsRemaining / 3600
                            let minutes = (scheduler.secondsRemaining % 3600) / 60
                            diaryDisplay = String(format: "%dh %dm", hours, minutes)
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

                Button(action: {
                    AppDelegate.shared?.diaryScheduler?.fireNow()
                }) {
                    Label("Open Diary Now", systemImage: "book.fill")
                        .foregroundColor(.primary)
                }
                .buttonStyle(.borderless)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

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

