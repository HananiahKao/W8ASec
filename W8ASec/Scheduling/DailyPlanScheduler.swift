import Foundation
import Combine

final class DailyPlanScheduler: ObservableObject {
    enum Status: Equatable {
        case freeTime
        case blocking(TimeBlock)
        case gap
        case unplannedDay
    }

    @Published private(set) var status: Status = .unplannedDay

    private let planManager: DailyPlanManager
    private let onStatusChange: (Status) -> Void
    private var timer: Timer?
    private var hasEvaluatedOnce = false

    init(planManager: DailyPlanManager, onStatusChange: @escaping (Status) -> Void = { _ in }) {
        self.planManager = planManager
        self.onStatusChange = onStatusChange
    }

    func start() {
        stop()
        hasEvaluatedOnce = false
        evaluateNow()
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            self?.evaluateNow()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func evaluateNow(now: Date = Date()) {
        planManager.reloadIfNewDay(now: now)

        let newStatus: Status
        if !planManager.plan.committed {
            newStatus = .unplannedDay
        } else if let block = planManager.block(covering: now) {
            switch block.mode {
            case .blocking:
                newStatus = .blocking(block)
            case .allowed, .freeTime:
                newStatus = .freeTime
            }
        } else {
            newStatus = .gap
        }

        guard !hasEvaluatedOnce || newStatus != status else { return }
        hasEvaluatedOnce = true
        status = newStatus
        onStatusChange(newStatus)
    }

    deinit {
        stop()
    }
}
