import Foundation

struct TimeBlock: Codable, Identifiable, Equatable {
    enum Mode: String, Codable { case blocking, allowed, freeTime }
    enum SourceKind: String, Codable { case event, reminder, none }

    var id: UUID
    var title: String
    var startTime: Date
    var endTime: Date
    var mode: Mode
    var sourceItemIdentifier: String?
    var sourceKind: SourceKind
    var sourceCalendarIdentifier: String?
}
