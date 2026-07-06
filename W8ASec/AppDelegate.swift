import AppKit
import SwiftUI
import ServiceManagement

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    var breakScheduler: BreakScheduler?
    var diaryScheduler: DiaryScheduler?
    var breakOverlayWindowController: BreakOverlayWindowController?
    var diaryPanelWindowController: DiaryPanelWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        breakOverlayWindowController = BreakOverlayWindowController()
        diaryPanelWindowController = DiaryPanelWindowController()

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
