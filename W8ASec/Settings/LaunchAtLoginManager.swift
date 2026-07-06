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
        print("[LaunchAtLogin] Attempting to ENABLE...")
        do {
            try SMAppService.mainApp.register()
            print("[LaunchAtLogin] ✅ register() succeeded")
            print("[LaunchAtLogin] Current status: \(SMAppService.mainApp.status)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.updateStatus()
                self?.isUpdating = false
            }
        } catch {
            print("[LaunchAtLogin] ❌ Failed to enable: \(error)")
            print("[LaunchAtLogin] Error details: Domain=\(error._domain), Code=\(error._code)")
            isUpdating = false
            updateStatus()
        }
    }

    private func disable() {
        print("[LaunchAtLogin] Attempting to DISABLE...")
        do {
            try SMAppService.mainApp.unregister()
            print("[LaunchAtLogin] ✅ unregister() succeeded")
            print("[LaunchAtLogin] Current status: \(SMAppService.mainApp.status)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.updateStatus()
                self?.isUpdating = false
            }
        } catch {
            print("[LaunchAtLogin] ❌ Failed to disable: \(error)")
            print("[LaunchAtLogin] Error details: Domain=\(error._domain), Code=\(error._code)")
            isUpdating = false
            updateStatus()
        }
    }

    private func updateStatus() {
        print("[LaunchAtLogin] Reading system status...")
        let systemStatus = SMAppService.mainApp.status
        print("[LaunchAtLogin] System status: \(systemStatus)")

        DispatchQueue.main.async { [weak self] in
            let actualStatus = systemStatus == .enabled
            print("[LaunchAtLogin] Parsed as enabled: \(actualStatus)")

            if self?.isEnabled != actualStatus {
                self?.isEnabled = actualStatus
                print("[LaunchAtLogin] Updated @Published isEnabled to: \(actualStatus)")
            } else {
                print("[LaunchAtLogin] No change needed (already \(actualStatus))")
            }
        }
    }
}
