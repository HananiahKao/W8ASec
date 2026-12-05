import Foundation

struct ScheduleItem: Identifiable, Equatable {
    enum Kind: String {
        case event
        case reminder
    }

    let id: String
    let kind: Kind
    let title: String
    let startTime: Date?
    let endTime: Date?
    let calendarIdentifier: String
}

struct ScheduleCalendar: Identifiable, Equatable {
    let id: String
    let title: String
}

enum ScheduleProviderError: Error, Equatable {
    case accessDenied
    case networkFailure
}
