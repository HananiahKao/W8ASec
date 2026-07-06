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
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
