import Foundation
import FoundationModels
import Observation

enum AIAvailabilityState {
    case available
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case unavailable(String)
}

@MainActor
@Observable
final class AICompanionSession {
    private(set) var availabilityState: AIAvailabilityState = .unavailable("Checking...")
    private(set) var isGenerating: Bool = false

    private var session: LanguageModelSession?
    private var lastDebounceTask: Task<Void, Never>?
    private let debounceInterval: TimeInterval = 3.0
    private var tokenCount: Int = 0
    private let maxContextTokens: Int = 4096
    private let summarizationThreshold: Int = 3000
    private var lastGeneratedText: String = ""

    init() {
        Task {
            await checkAvailability()
        }
    }

    func startSession() {
        if case .available = availabilityState {
            do {
                session = try LanguageModelSession()
                tokenCount = 0
                lastGeneratedText = ""
            } catch {
                print("Failed to create LanguageModelSession: \(error)")
            }
        }
    }

    func endSession() {
        session = nil
        tokenCount = 0
        lastDebounceTask?.cancel()
    }

    func onDiaryTextChanged(_ text: String, entry: DiaryEntry) {
        lastDebounceTask?.cancel()
        lastDebounceTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(debounceInterval * 1_000_000_000))
            if !Task.isCancelled {
                await generateQuestion(for: text, entry: entry)
            }
        }
    }

    private func generateQuestion(for text: String, entry: DiaryEntry) async {
        guard case .available = availabilityState,
              let session = session,
              !text.isEmpty else { return }

        isGenerating = true
        defer { isGenerating = false }

        do {
            let previousQuestionsContext = entry.questions
                .suffix(2)
                .map { "Q: \($0.text)" }
                .joined(separator: "\n")

            let contextHint = previousQuestionsContext.isEmpty ? "" : "Previous questions:\n\(previousQuestionsContext)\n\n"

            let prompt = """
                \(contextHint)Based on what the user just wrote in their diary: "\(text)"

                Ask a single, brief, empathetic reflective question to help them think deeper about their thoughts and feelings.
                Keep the question under 15 words.
                Don't repeat previous questions.
                Be conversational and warm.
                Respond with just the question, nothing else.
                """

            let response = try await session.respond(to: prompt, options: GenerationOptions())
            let responseText = (response.content as? String ?? "").trimmingCharacters(in: .whitespaces)

            if !responseText.isEmpty && responseText != lastGeneratedText {
                let question = DiaryQuestion(text: responseText)
                entry.addQuestion(question)
                DiaryStore.shared.save(entry)
                lastGeneratedText = responseText
                updateTokenCount(prompt: prompt, response: responseText)
            }
        } catch {
            print("Error generating question: \(error)")
        }
    }

    private func updateTokenCount(prompt: String, response: String) {
        tokenCount = estimateTokenCount(prompt) + estimateTokenCount(response)

        if tokenCount > summarizationThreshold {
            print("Token count (\(tokenCount)) approaching limit (\(summarizationThreshold))")
        }
    }

    private func estimateTokenCount(_ text: String) -> Int {
        let words = text.split(separator: " ").count
        return Int(Double(words) * 1.3)
    }

    private func checkAvailability() {
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            availabilityState = .available
            startSession()
        case .unavailable(.deviceNotEligible):
            availabilityState = .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled):
            availabilityState = .appleIntelligenceNotEnabled
        case .unavailable(.modelNotReady):
            availabilityState = .modelNotReady
        case .unavailable(let other):
            availabilityState = .unavailable("Unknown: \(other)")
        @unknown default:
            availabilityState = .unavailable("Unknown availability state")
        }
    }
}
