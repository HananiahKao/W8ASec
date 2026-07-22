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

        let desktopURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
        let fileURL = desktopURL.appendingPathComponent(filename)

        try markdown.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }
}
