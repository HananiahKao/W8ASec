import SwiftUI
import SwiftData

struct DiaryPanelView: View {
    let entry: DiaryEntry
    let onDismiss: () -> Void
    @State private var aiSession = AICompanionSession()
    @State private var navigationState = DiaryNavigationState()

    var body: some View {
        HStack(spacing: 0) {
            DiarySidebarView(navigationState: navigationState)

            Divider()

            Group {
                switch navigationState.currentMode {
                case .today:
                    HStack(spacing: 16) {
                        ZStack(alignment: .bottomTrailing) {
                            DiaryEditorView(
                                text: .init(
                                    get: { entry.text },
                                    set: { newText in
                                        entry.updateText(newText)
                                        DiaryStore.shared.save(entry)
                                        aiSession.onDiaryTextChanged(newText, entry: entry)
                                    }
                                ),
                                entry: entry
                            )
                        }

                        Divider()

                        AICompanionView(entry: entry, aiSession: aiSession)
                    }

                case .pastEntry(let pastEntry):
                    readOnlyEntryView(pastEntry)
                }
            }
            .padding()
        }
    }

    @ViewBuilder
    private func readOnlyEntryView(_ entry: DiaryEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Past Entry")
                    .font(.headline)
                Spacer()
                Image(systemName: "lock.fill")
                    .foregroundColor(.gray)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(entry.text.isEmpty ? "*No text*" : entry.text)
                        .textSelection(.enabled)

                    if !entry.questions.isEmpty {
                        Divider()

                        Text("Reflective Questions")
                            .font(.caption)
                            .foregroundColor(.gray)

                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(entry.questions, id: \.askedAt) { question in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(question.text)
                                        .font(.caption)
                                    Text(timeFormatted(question.askedAt))
                                        .font(.caption2)
                                        .foregroundColor(.gray)
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func timeFormatted(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

#Preview {
    let entry = DiaryEntry(date: Date(), text: "Sample diary entry...")
    return DiaryPanelView(entry: entry, onDismiss: {})
}
