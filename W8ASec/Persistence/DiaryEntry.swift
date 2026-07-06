import Foundation
import SwiftData

@Model
final class DiaryEntry {
    var date: Date
    var text: String = ""
    var questions: [DiaryQuestion] = []
    var createdAt: Date
    var updatedAt: Date

    init(date: Date, text: String = "") {
        self.date = Calendar.current.startOfDay(for: date)
        self.text = text
        self.createdAt = Date()
        self.updatedAt = Date()
        self.questions = []
    }

    func updateText(_ newText: String) {
        text = newText
        updatedAt = Date()
    }

    func addQuestion(_ question: DiaryQuestion) {
        questions.append(question)
        updatedAt = Date()
    }
}

struct DiaryQuestion: Codable {
    let text: String
    let askedAt: Date

    init(text: String, askedAt: Date = Date()) {
        self.text = text
        self.askedAt = askedAt
    }
}
