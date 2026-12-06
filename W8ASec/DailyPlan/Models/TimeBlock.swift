import Foundation

struct TimeBlock: Codable, Identifiable, Equatable {
    /// Only two real states: `blocking` (shields the screen) and `allowed` (doesn't) — the more
    /// intuitive opposite of `blocking` than the old separate `freeTime` case, which was
    /// functionally identical and only added confusing UI, so it's gone from the picker. A plan
    /// saved before this change may still have the raw string "freeTime" on disk, so decoding
    /// maps it onto `allowed` instead of failing.
    enum Mode: String, Codable {
        case blocking, allowed

        init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            switch raw {
            case "blocking": self = .blocking
            case "allowed", "freeTime": self = .allowed
            default:
                throw DecodingError.dataCorruptedError(in: try decoder.singleValueContainer(), debugDescription: "Unknown TimeBlock.Mode raw value: \(raw)")
            }
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(rawValue)
        }
    }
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
