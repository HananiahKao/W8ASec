import Foundation
import SwiftData

@MainActor
final class DiaryStore {
    static let shared = DiaryStore()

    private let modelContainer: ModelContainer
    private let modelContext: ModelContext

    init() {
        do {
            let config = ModelConfiguration(isStoredInMemoryOnly: false)
            modelContainer = try ModelContainer(for: DiaryEntry.self, configurations: config)
            modelContext = ModelContext(modelContainer)
        } catch {
            fatalError("Could not initialize DiaryStore: \(error)")
        }
    }

    func entry(for date: Date) -> DiaryEntry {
        let targetDate = Calendar.current.startOfDay(for: date)

        let descriptor = FetchDescriptor<DiaryEntry>(
            predicate: #Predicate { $0.date == targetDate }
        )

        do {
            if let existing = try modelContext.fetch(descriptor).first {
                return existing
            } else {
                let newEntry = DiaryEntry(date: targetDate)
                modelContext.insert(newEntry)
                try modelContext.save()
                return newEntry
            }
        } catch {
            print("Error fetching or creating entry: \(error)")
            return DiaryEntry(date: targetDate)
        }
    }

    func entries(in range: ClosedRange<Date>) -> [DiaryEntry] {
        let startDate = Calendar.current.startOfDay(for: range.lowerBound)
        let endDate = Calendar.current.startOfDay(for: range.upperBound)

        let descriptor = FetchDescriptor<DiaryEntry>(
            predicate: #Predicate { $0.date >= startDate && $0.date <= endDate },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            print("Error fetching entries: \(error)")
            return []
        }
    }

    func save(_ entry: DiaryEntry) {
        do {
            try modelContext.save()
        } catch {
            print("Error saving entry: \(error)")
        }
    }

    func allEntries() -> [DiaryEntry] {
        let descriptor = FetchDescriptor<DiaryEntry>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            print("Error fetching all entries: \(error)")
            return []
        }
    }

    func entriesBefore(date: Date) -> [DiaryEntry] {
        let targetDate = Calendar.current.startOfDay(for: date)

        let descriptor = FetchDescriptor<DiaryEntry>(
            predicate: #Predicate { $0.date < targetDate },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            print("Error fetching entries before \(date): \(error)")
            return []
        }
    }

    var hasEntries: Bool {
        let descriptor = FetchDescriptor<DiaryEntry>()
        do {
            let count = try modelContext.fetchCount(descriptor)
            return count > 0
        } catch {
            print("Error checking for entries: \(error)")
            return false
        }
    }

    var container: ModelContainer {
        modelContainer
    }
}
