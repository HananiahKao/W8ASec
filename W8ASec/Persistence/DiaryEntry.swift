import Foundation
import SwiftData

@Model
final class DiaryEntry {
    var date: Date
    var text: String = ""
    var questions: [DiaryQuestion] = []
    var appendments: [Appendment] = []
    var createdAt: Date
    var updatedAt: Date

    init(date: Date, text: String = "") {
        self.date = Calendar.current.startOfDay(for: date)
        self.text = text
        self.createdAt = Date()
        self.updatedAt = Date()
        self.questions = []
        self.appendments = []
    }

    func updateText(_ newText: String) {
        text = newText
        updatedAt = Date()
    }

    func addQuestion(_ question: DiaryQuestion) {
        questions.append(question)
        updatedAt = Date()
    }

    func appendText(_ newText: String) {
        let appendment = Appendment(text: newText, addedAt: Date())
        appendments.append(appendment)
        updatedAt = Date()
    }
}

struct Appendment: Codable {
    let text: String
    let addedAt: Date

    init(text: String, addedAt: Date = Date()) {
        self.text = text
        self.addedAt = addedAt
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
