import AppKit
import SwiftUI
import SwiftData

final class DiaryPanelWindowController: NSObject {
    private var window: NSWindow?
    private var currentEntry: DiaryEntry?

    func show() {
        guard let screen = NSScreen.main else { return }

        let entry = DiaryStore.shared.entry(for: Date())
        currentEntry = entry

        if window == nil {
            let panelView = DiaryPanelView(entry: entry, onDismiss: { [weak self] in
                self?.dismiss()
            })

            let hostingController = NSHostingController(rootView: panelView)
            hostingController.view.frame = NSRect(x: 0, y: 0, width: 900, height: 600)
            let window = NSWindow(contentViewController: hostingController)

            let panelWidth: CGFloat = 900
            let panelHeight: CGFloat = 600
            let x = (screen.frame.width - panelWidth) / 2 + screen.frame.minX
            let y = (screen.frame.height - panelHeight) / 2 + screen.frame.minY

            window.setFrame(NSRect(x: x, y: y, width: panelWidth, height: panelHeight), display: true)
            window.styleMask = [.titled, .closable, .resizable]
            window.title = "Diary — " + DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .none)
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.isMovable = true
            window.hasShadow = true
            window.minSize = NSSize(width: 600, height: 400)

            self.window = window
        }

        window?.makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        if let entry = currentEntry {
            DiaryStore.shared.save(entry)
        }

        guard let window = window else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            window.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            window.orderOut(nil)
            self?.window = nil
        }
    }
}
