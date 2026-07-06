import AppKit
import SwiftUI

class DiaryPanelWindowController: NSObject {
    private var window: NSWindow?

    func show() {
        guard let screen = NSScreen.main else { return }

        if window == nil {
            let panelView = DiaryPanelView(onDismiss: { [weak self] in
                self?.dismiss()
            })

            let hostingController = NSHostingController(rootView: panelView)
            let window = NSWindow(contentViewController: hostingController)

            let panelWidth: CGFloat = 900
            let panelHeight: CGFloat = 600
            let x = (screen.frame.width - panelWidth) / 2 + screen.frame.minX
            let y = (screen.frame.height - panelHeight) / 2 + screen.frame.minY

            window.setFrame(NSRect(x: x, y: y, width: panelWidth, height: panelHeight), display: true)
            window.styleMask = [.titled, .closable, .resizable]
            window.title = "Diary"
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.isMovable = true
            window.hasShadow = true

            self.window = window
        }

        window?.makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        guard let window = window else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            window.animator().alphaValue = 0
        } completionHandler: {
            window.orderOut(nil)
        }
    }
}
