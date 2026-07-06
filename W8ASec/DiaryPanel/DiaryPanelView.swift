import SwiftUI
import SwiftData

struct DiaryPanelView: View {
    let entry: DiaryEntry
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            DiaryEditorView(text: .init(
                get: { entry.text },
                set: { entry.updateText($0) }
            ))

            Divider()

            VStack(alignment: .leading) {
                Text("Reflection")
                    .font(.headline)
                    .padding(.bottom, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if entry.questions.isEmpty {
                            Text("Questions will appear as you write...")
                                .foregroundColor(.secondary)
                                .font(.caption)
                        } else {
                            ForEach(entry.questions.indices, id: \.self) { index in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Q: \(entry.questions[index].text)")
                                        .font(.system(.body, design: .default))
                                        .foregroundColor(.primary)

                                    Text(entry.questions[index].askedAt.formatted(date: .omitted, time: .shortened))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .padding(8)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(4)
                            }
                        }
                        Spacer()
                    }
                }

                Spacer()
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding()
    }
}

#Preview {
    do {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: DiaryEntry.self, configurations: config)
        let entry = DiaryEntry(date: Date(), text: "Sample diary entry...")

        return DiaryPanelView(entry: entry, onDismiss: {})
            .modelContainer(container)
    } catch {
        return Text("Error: \(error)")
    }
}
