//
//  W8ASecApp.swift
//  W8ASec
//
//  Created by Hananiah on 2026/7/6.
//

import SwiftUI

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
    @AppStorage("breakIntervalMinutes") private var breakIntervalMinutes: Int = 50
    @AppStorage("diaryIntervalHours") private var diaryIntervalHours: Int = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("W8ASec")
                    .font(.headline)
                Spacer()
            }
            .padding(.bottom, 8)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Label("Break in \(breakIntervalMinutes) min", systemImage: "clock")
                    .font(.caption)
                Label("Diary in \(diaryIntervalHours) hrs", systemImage: "book")
                    .font(.caption)
            }

            Divider()

            VStack(spacing: 8) {
                Button(action: {
                    AppDelegate.shared?.breakScheduler?.fireNow()
                }) {
                    Label("Skip Next Break", systemImage: "forward.fill")
                        .foregroundColor(.black)
                }
                .buttonStyle(.borderless)

                Button(action: {
                    AppDelegate.shared?.diaryScheduler?.fireNow()
                }) {
                    Label("Open Diary Now", systemImage: "book.fill")
                        .foregroundColor(.black)
                }
                .buttonStyle(.borderless)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            Button(action: {
                AppDelegate.shared?.settingsWindowController?.show()
            }) {
                Label("Settings", systemImage: "gear")
                    .foregroundColor(.black)
            }
            .buttonStyle(.borderless)
        }
        .padding()
        .frame(width: 240)
    }
}

