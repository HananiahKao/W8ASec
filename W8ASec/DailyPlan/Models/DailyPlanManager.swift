import Combine
import Foundation

final class DailyPlanManager: ObservableObject {
    @Published private(set) var plan: DailyPlan

    private let store: DailyPlanStore
    private let fileURL: URL

    init(store: DailyPlanStore = DailyPlanStore(), fileURL: URL = DailyPlanStore.defaultFileURL) {
        self.store = store
        self.fileURL = fileURL
        self.plan = store.load(from: fileURL)
    }

    func addBlock(_ block: TimeBlock) {
        plan.blocks.append(block)
        persist()
    }

    func removeBlock(id: UUID) {
        plan.blocks.removeAll { $0.id == id }
        persist()
    }

    func updateBlock(_ block: TimeBlock) {
        guard let index = plan.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        plan.blocks[index] = block
        persist()
    }

    func commit() {
        plan.committed = true
        persist()
    }

    func reloadIfNewDay(now: Date = Date()) {
        guard !Calendar.current.isDate(plan.date, inSameDayAs: now) else { return }
        plan = DailyPlan.empty(for: now)
        persist()
    }

    func block(covering date: Date) -> TimeBlock? {
        let covering = plan.blocks
            .filter { $0.startTime <= date && date < $0.endTime }
            .sorted { $0.startTime < $1.startTime }
        if let blocking = covering.first(where: { $0.mode == .blocking }) {
            return blocking
        }
        return covering.first
    }

    private func persist() {
        do {
            try store.save(plan, to: fileURL)
        } catch {
            #if DEBUG
            print("DailyPlanManager: failed to save plan: \(error)")
            #endif
        }
    }
}
