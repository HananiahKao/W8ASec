import Foundation
import SwiftUI

class BreakScheduler {
    @AppStorage("breakIntervalMinutes") private var breakIntervalMinutes: Int = 50
    private var timer: Timer?
    private let onFire: () -> Void

    init(onFire: @escaping () -> Void) {
        self.onFire = onFire
    }

    func start() {
        let interval = TimeInterval(breakIntervalMinutes * 60)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.onFire()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func restart(interval: TimeInterval) {
        stop()
        breakIntervalMinutes = Int(interval / 60)
        start()
    }

    func fireNow() {
        onFire()
        stop()
        start()
    }

    func updateIntervalIfChanged() {
        // Check if @AppStorage value changed and restart with new interval
        stop()
        start()
    }

    deinit {
        stop()
    }
}
