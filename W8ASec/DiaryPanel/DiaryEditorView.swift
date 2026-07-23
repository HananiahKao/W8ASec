import SwiftUI

struct DiaryEditorView: View {
    @Binding var text: String
    let entry: DiaryEntry?
    @State private var showExportSuccess = false
    @State private var exportError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Today's Thoughts")
                    .font(.headline)

                Spacer()

                if !text.isEmpty, let entry = entry {
                    Button(action: { exportEntry(entry) }) {
                        Label("Export", systemImage: "arrow.up.doc")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                }
            }

            TextEditor(text: $text)
                .border(Color.gray.opacity(0.3))
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showExportSuccess {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text("Exported successfully")
                        .font(.caption)
                }
                .transition(.opacity)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        withAnimation {
                            showExportSuccess = false
                        }
                    }
                }
            }

            if let error = exportError {
                HStack {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundColor(.red)
                    Text(error)
                        .font(.caption)
                }
            }
        }
        .padding()
    }

    private func exportEntry(_ entry: DiaryEntry) {
        do {
            _ = try DiaryExporter.exportToFile(entry)
            withAnimation {
                showExportSuccess = true
                exportError = nil
            }
        } catch {
            withAnimation {
                exportError = "Export failed: \(error.localizedDescription)"
                showExportSuccess = false
            }
        }
    }
}

#Preview {
    @Previewable @State var text = "Sample entry..."
    let entry = DiaryEntry(date: Date(), text: "Sample entry...")
    DiaryEditorView(text: $text, entry: entry)
}
