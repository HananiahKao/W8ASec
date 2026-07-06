import SwiftUI
import SwiftData

struct AICompanionView: View {
    let entry: DiaryEntry
    let aiSession: AICompanionSession

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("AI Companion")
                    .font(.headline)

                Spacer()

                if aiSession.isGenerating {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .padding(.bottom, 8)

            switch aiSession.availabilityState {
            case .available:
                availableView

            case .deviceNotEligible:
                fallbackView(
                    title: "Device Not Supported",
                    message: "Apple Intelligence requires a newer Mac with Apple silicon."
                )

            case .appleIntelligenceNotEnabled:
                fallbackView(
                    title: "Apple Intelligence Disabled",
                    message: "Enable Apple Intelligence in System Settings > Apple Intelligence & Siri to get AI assistance.",
                    actionLabel: "Open Settings",
                    action: {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Siri-Settings.extension")!)
                    }
                )

            case .modelNotReady:
                fallbackView(
                    title: "Loading...",
                    message: "The AI model is downloading. Please wait."
                )

            case .unavailable(let reason):
                fallbackView(
                    title: "Not Available",
                    message: "AI companion is unavailable: \(reason)"
                )
            }
        }
    }

    private var availableView: some View {
        VStack(alignment: .leading, spacing: 8) {
            if entry.questions.isEmpty {
                Text("Start writing to receive reflective questions...")
                    .foregroundColor(.secondary)
                    .font(.caption)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(4)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(entry.questions.indices, id: \.self) { index in
                            let question = entry.questions[index]
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: "lightbulb.fill")
                                        .foregroundColor(.yellow)
                                        .font(.caption)
                                    Text("Reflection")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Spacer()
                                    Text(question.askedAt.formatted(date: .omitted, time: .shortened))
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }

                                Text(question.text)
                                    .font(.body)
                                    .lineLimit(5)
                                    .foregroundColor(.primary)
                            }
                            .padding(10)
                            .background(Color.blue.opacity(0.05))
                            .cornerRadius(6)
                        }
                    }
                }
            }

            Spacer()

            HStack {
                Image(systemName: "sparkles")
                    .font(.caption)
                Text("Powered by Apple Intelligence")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 8)
        }
        .onAppear {
            aiSession.startSession()
        }
        .onDisappear {
            aiSession.endSession()
        }
    }

    private func fallbackView(
        title: String,
        message: String,
        actionLabel: String? = nil,
        action: (() -> Void)? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundColor(.primary)

            Text(message)
                .font(.caption)
                .foregroundColor(.secondary)

            if let actionLabel = actionLabel, let action = action {
                Button(action: action) {
                    Text(actionLabel)
                        .font(.caption)
                        .foregroundColor(.blue)
                }
                .buttonStyle(.borderless)
            }

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

#Preview {
    let entry = DiaryEntry(date: Date(), text: "Test entry")
    return AICompanionView(entry: entry, aiSession: AICompanionSession())
}
