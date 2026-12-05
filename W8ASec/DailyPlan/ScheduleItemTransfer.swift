import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// `Transferable`/`Codable` wrapper carrying a `ScheduleItem`'s fields for drag-and-drop
/// payloads. In practice this always wraps a reminder (dragged from `UnplacedReminderListView`
/// onto `TimeGridView`), but the wrapper itself makes no assumption about `kind`.
///
/// Uses the system `.json` content type rather than a custom exported `UTType`, since a custom
/// type would need a matching `UTExportedTypeDeclarations` entry in Info.plist to be recognized
/// by drop targets — easy to omit and silently breaks drags. Decoding is defensive regardless.
struct ScheduleItemTransfer: Codable, Transferable {
    var id: String
    var kind: ScheduleItem.Kind.RawValue
    var title: String
    var startTime: Date?
    var endTime: Date?
    var calendarIdentifier: String

    init(_ item: ScheduleItem) {
        id = item.id
        kind = item.kind.rawValue
        title = item.title
        startTime = item.startTime
        endTime = item.endTime
        calendarIdentifier = item.calendarIdentifier
    }

    var scheduleItem: ScheduleItem? {
        guard let kind = ScheduleItem.Kind(rawValue: kind) else { return nil }
        return ScheduleItem(id: id, kind: kind, title: title, startTime: startTime, endTime: endTime, calendarIdentifier: calendarIdentifier)
    }

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }
}
