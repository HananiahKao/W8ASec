import Foundation
import SwiftUI

class DiaryScheduler {
    @AppStorage("diaryIntervalHours") private var diaryIntervalHours: Int = 3
    private var timer: Timer?
    private let onFire: () -> Void

    init(onFire: @escaping () -> Void) {
        self.onFire = onFire
    }

    func start() {
        let interval = TimeInterval(diaryIntervalHours * 3600)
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
        diaryIntervalHours = Int(interval / 3600)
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
