import Foundation
import ServiceManagement
import Combine

class LaunchAtLoginManager: ObservableObject {
    @Published var isEnabled: Bool = false
    private var isUpdating = false

    init() {
        updateStatus()
    }

    func toggle() {
        isUpdating = true
        if isEnabled {
            disable()
        } else {
            enable()
        }
    }

    private func enable() {
        do {
            try SMAppService.mainApp.register()
            print("Successfully enabled launch at login")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.updateStatus()
                self?.isUpdating = false
            }
        } catch {
            print("Failed to enable launch at login: \(error)")
            isUpdating = false
            updateStatus()
        }
    }

    private func disable() {
        do {
            try SMAppService.mainApp.unregister()
            print("Successfully disabled launch at login")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.updateStatus()
                self?.isUpdating = false
            }
        } catch {
            print("Failed to disable launch at login: \(error)")
            isUpdating = false
            updateStatus()
        }
    }

    private func updateStatus() {
        DispatchQueue.main.async { [weak self] in
            let actualStatus = SMAppService.mainApp.status == .enabled
            if self?.isEnabled != actualStatus {
                self?.isEnabled = actualStatus
                print("Updated launch at login status to: \(actualStatus)")
            }
        }
    }
}
