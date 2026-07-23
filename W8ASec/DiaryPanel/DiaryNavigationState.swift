import Foundation
import Observation

@MainActor
@Observable
final class DiaryNavigationState {
    enum ViewMode {
        case today
        case pastEntry(DiaryEntry)
    }

    var currentMode: ViewMode = .today

    func selectToday() {
        currentMode = .today
    }

    func selectPastEntry(_ entry: DiaryEntry) {
        currentMode = .pastEntry(entry)
    }
}
