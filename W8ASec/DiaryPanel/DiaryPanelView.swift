import SwiftUI
import SwiftData

struct DiaryPanelView: View {
    let entry: DiaryEntry
    let onDismiss: () -> Void
    @State private var aiSession = AICompanionSession()

    var body: some View {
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
        .padding()
    }
}

#Preview {
    let entry = DiaryEntry(date: Date(), text: "Sample diary entry...")
    return DiaryPanelView(entry: entry, onDismiss: {})
}
