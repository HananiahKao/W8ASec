import Foundation
import ServiceManagement
import Combine

class LaunchAtLoginManager: ObservableObject {
    @Published var isEnabled: Bool = false

    init() {
        updateStatus()
    }

    func toggle() {
        if isEnabled {
            disable()
        } else {
            enable()
        }
    }

    private func enable() {
        do {
            try SMAppService.mainApp.register()
            updateStatus()
        } catch {
            print("Failed to enable launch at login: \(error)")
        }
    }

    private func disable() {
        do {
            try SMAppService.mainApp.unregister()
            updateStatus()
        } catch {
            print("Failed to disable launch at login: \(error)")
        }
    }

    private func updateStatus() {
        DispatchQueue.main.async {
            self.isEnabled = SMAppService.mainApp.status == .enabled
        }
    }
}
