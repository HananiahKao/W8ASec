import AppKit
import SwiftUI
import ServiceManagement

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    static var shared: AppDelegate?

    var breakScheduler: BreakScheduler?
    var breakOverlayWindowController: BreakOverlayWindowController?
    var settingsWindowController: SettingsWindowController?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self

        breakOverlayWindowController = BreakOverlayWindowController()
        settingsWindowController = SettingsWindowController()

        breakScheduler = BreakScheduler { [weak self] in
            self?.breakOverlayWindowController?.show()
        }

        breakScheduler?.start()

        setupSleepWakeHandlers()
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
    }

    private func handleMacDidWake() {
        breakOverlayWindowController?.forceDismiss()
        breakScheduler?.start()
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
