import SwiftUI

struct DiaryEditorView: View {
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading) {
            Text("Today's Thoughts")
                .font(.headline)
                .padding(.bottom, 8)

            TextEditor(text: $text)
                .border(Color.gray.opacity(0.3))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding()
    }
}

#Preview {
    @Previewable @State var text = "Sample entry..."
    DiaryEditorView(text: $text)
}
