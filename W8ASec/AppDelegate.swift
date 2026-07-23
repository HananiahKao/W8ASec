import AppKit
import SwiftUI
import ServiceManagement

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    static var shared: AppDelegate?

    var breakScheduler: BreakScheduler?
    var diaryScheduler: DiaryScheduler?
    var breakOverlayWindowController: BreakOverlayWindowController?
    var diaryPanelWindowController: DiaryPanelWindowController?
    var settingsWindowController: SettingsWindowController?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var midnightExportTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self

        breakOverlayWindowController = BreakOverlayWindowController()
        diaryPanelWindowController = DiaryPanelWindowController()
        settingsWindowController = SettingsWindowController()

        breakScheduler = BreakScheduler { [weak self] in
            self?.breakOverlayWindowController?.show()
        }
        diaryScheduler = DiaryScheduler { [weak self] in
            self?.diaryPanelWindowController?.show()
        }

        breakScheduler?.start()
        diaryScheduler?.start()

        setupSleepWakeHandlers()
        setupMidnightExport()
    }

    private func setupSleepWakeHandlers() {
        let workspace = NSWorkspace.shared

        sleepObserver = NotificationCenter.default.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: workspace,
            queue: OperationQueue.main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleMacWillSleep()
            }
        }

        wakeObserver = NotificationCenter.default.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: workspace,
            queue: OperationQueue.main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleMacDidWake()
            }
        }
    }

    private func handleMacWillSleep() {
        breakScheduler?.stop()
        diaryScheduler?.stop()
    }

    private func handleMacDidWake() {
        breakOverlayWindowController?.forceDismiss()
        breakScheduler?.start()
        diaryScheduler?.start()
    }

    private func setupMidnightExport() {
        midnightExportTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.checkAndExportAtMidnight()
        }
    }

    private func checkAndExportAtMidnight() {
        let now = Date()
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute], from: now)

        if components.hour == 0 && components.minute == 0 {
            exportTodaysDiary()
        }
    }

    private func exportTodaysDiary() {
        let entry = DiaryStore.shared.entry(for: Date())
        do {
            let url = try DiaryExporter.exportToFile(entry)
            print("[AppDelegate] Auto-exported diary at midnight: \(url)")
        } catch {
            print("[AppDelegate] Failed to auto-export diary: \(error)")
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    deinit {
        if let observer = sleepObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = wakeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
