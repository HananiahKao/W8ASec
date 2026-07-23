import Foundation

final class DiaryExporter {
    static func generateMarkdown(from entry: DiaryEntry) -> String {
        var markdown = ""

        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .long
        markdown += "# \(dateFormatter.string(from: entry.date))\n\n"

        markdown += "## Entry\n\n"
        markdown += entry.text.isEmpty ? "*No text*" : entry.text
        markdown += "\n\n"

        if !entry.questions.isEmpty {
            markdown += "## Reflective Questions\n\n"
            for question in entry.questions {
                let timeFormatter = DateFormatter()
                timeFormatter.timeStyle = .short
                let time = timeFormatter.string(from: question.askedAt)
                markdown += "- \(question.text) *(asked at \(time))*\n"
            }
        }

        return markdown
    }

    static func exportToFile(_ entry: DiaryEntry) throws -> URL {
        let markdown = generateMarkdown(from: entry)

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let dateString = dateFormatter.string(from: entry.date)
        let filename = "diary_\(dateString).md"

        print("[DiaryExporter] Starting export for \(filename)")

        let containerURL = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        print("[DiaryExporter] Container URL: \(containerURL)")

        let diariesURL = containerURL.appendingPathComponent("W8ASec Diaries", isDirectory: true)
        print("[DiaryExporter] Diaries URL: \(diariesURL)")

        try FileManager.default.createDirectory(at: diariesURL, withIntermediateDirectories: true)
        print("[DiaryExporter] Directory created successfully")

        let fileURL = diariesURL.appendingPathComponent(filename)
        print("[DiaryExporter] Writing to: \(fileURL)")

        try markdown.write(to: fileURL, atomically: true, encoding: .utf8)
        print("[DiaryExporter] Export successful!")
        return fileURL
    }
}
