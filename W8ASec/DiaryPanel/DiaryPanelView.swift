import SwiftUI

struct DiaryPanelView: View {
    @State private var entryText: String = ""
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            DiaryEditorView(text: $entryText)

            Divider()

            VStack(alignment: .leading) {
                Text("Reflection")
                    .font(.headline)
                    .padding(.bottom, 8)

                Text("AI companion coming soon...")
                    .foregroundColor(.secondary)

                Spacer()
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding()
    }
}

#Preview {
    DiaryPanelView(onDismiss: {})
}
