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
        @AppStorage("appendOnlyMode") var appendOnlyMode = false

        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Past Entry")
                        .font(.headline)
                    Text(dateFormatted(entry.date))
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                Spacer()
                HStack(spacing: 12) {
                    Button(action: { copyToClipboard(entry.text) }) {
                        Image(systemName: "doc.on.doc")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)

                    Button(action: { exportEntry(entry) }) {
                        Image(systemName: "arrow.up.doc")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)

                    Image(systemName: appendOnlyMode ? "pencil.circle.fill" : "lock.fill")
                        .foregroundColor(appendOnlyMode ? .blue : .gray)
                        .font(.caption)
                }
            }

            Divider()

            // Metadata
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Created")
                        .font(.caption2)
                        .foregroundColor(.gray)
                    Text(timeFormatted(entry.createdAt))
                        .font(.caption)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Updated")
                        .font(.caption2)
                        .foregroundColor(.gray)
                    Text(timeFormatted(entry.updatedAt))
                        .font(.caption)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Words")
                        .font(.caption2)
                        .foregroundColor(.gray)
                    Text("\(entry.text.split(separator: " ").count)")
                        .font(.caption)
                }

                Spacer()
            }
            .padding(8)
            .background(Color(.controlBackgroundColor))
            .cornerRadius(6)

            // Content
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Original text
                    Text(entry.text.isEmpty ? "*No text*" : entry.text)
                        .textSelection(.enabled)
                        .font(.body)
                        .lineSpacing(4)

                    // Reflective questions
                    if !entry.questions.isEmpty {
                        Divider()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Reflective Questions")
                                .font(.subheadline)
                                .fontWeight(.semibold)

                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(Array(entry.questions.enumerated()), id: \.element.askedAt) { index, question in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 8) {
                                            Text("\(index + 1).")
                                                .font(.caption)
                                                .foregroundColor(.gray)
                                            Text(question.text)
                                                .font(.body)
                                        }
                                        Text(timeFormatted(question.askedAt))
                                            .font(.caption2)
                                            .foregroundColor(.gray)
                                    }
                                    .padding(8)
                                    .background(Color(.controlBackgroundColor))
                                    .cornerRadius(4)
                                }
                            }
                        }
                    }

                    // Appendments
                    if !entry.appendments.isEmpty {
                        Divider()

                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(entry.appendments.enumerated()), id: \.element.addedAt) { index, appendment in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Appendment")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                        Text(dateFormatted(appendment.addedAt))
                                            .font(.caption2)
                                            .foregroundColor(.gray)
                                        Spacer()
                                    }

                                    Text(appendment.text)
                                        .textSelection(.enabled)
                                        .font(.body)
                                        .lineSpacing(4)
                                }
                                .padding(8)
                                .background(Color(.controlBackgroundColor))
                                .cornerRadius(4)
                            }
                        }
                    }

                    // Append-only editor
                    if appendOnlyMode {
                        Divider()

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Add Note")
                                .font(.caption)
                                .foregroundColor(.gray)

                            TextEditor(text: .init(
                                get: { "" },
                                set: { newText in
                                    if !newText.isEmpty {
                                        entry.appendText(newText)
                                        DiaryStore.shared.save(entry)
                                    }
                                }
                            ))
                            .border(Color.gray.opacity(0.3))
                            .frame(height: 60)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func copyToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func exportEntry(_ entry: DiaryEntry) {
        do {
            _ = try DiaryExporter.exportToFile(entry)
            print("[DiaryPanel] Exported past entry: \(dateFormatted(entry.date))")
        } catch {
            print("[DiaryPanel] Failed to export: \(error)")
        }
    }

    private func dateFormatted(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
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
