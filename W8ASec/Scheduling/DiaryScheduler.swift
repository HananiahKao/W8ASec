import Foundation
import SwiftUI
import Combine

class DiaryScheduler: ObservableObject {
    @AppStorage("diaryIntervalHours") private var diaryIntervalHours: Int = 3
    @Published var secondsRemaining: Int = 0

    private var timer: Timer?
    private var countdownTimer: Timer?
    private var fireTime: Date?
    private let onFire: () -> Void

    init(onFire: @escaping () -> Void) {
        self.onFire = onFire
    }

    func start() {
        stop()
        let interval = TimeInterval(diaryIntervalHours * 3600)
        fireTime = Date().addingTimeInterval(interval)
        secondsRemaining = Int(interval)

        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.onFire()
            self?.start()
        }

        startCountdown()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        secondsRemaining = 0
    }

    func restart(interval: TimeInterval) {
        stop()
        diaryIntervalHours = Int(interval / 3600)
        start()
    }

    func fireNow() {
        onFire()
        start()
    }

    func updateIntervalIfChanged() {
        stop()
        start()
    }

    private func startCountdown() {
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let fireTime = self.fireTime else { return }
            let remaining = Int(fireTime.timeIntervalSinceNow)
            self.secondsRemaining = max(0, remaining)
        }
    }

    deinit {
        stop()
    }
}
