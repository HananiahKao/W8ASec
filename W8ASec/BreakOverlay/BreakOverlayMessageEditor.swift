import SwiftUI

struct BreakOverlayMessageEditor: View {
    @Binding var customMessage: String
    @Binding var messageFont: String
    @Binding var messageColor: Color
    @Environment(\.dismiss) var dismiss

    @State private var showMoreFonts = false

    let curatedFonts: [(String, String)] = [
        ("San Francisco", "San Francisco"),
        ("Courier New", "Courier New"),
        ("Arial", "Arial"),
        ("Times New Roman", "Times New Roman"),
        ("Menlo", "Menlo"),
        ("Monaco", "Monaco")
    ]

    var body: some View {
        VStack(spacing: 24) {
            // Header
            HStack {
                Text("Message Settings")
                    .font(.headline)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding()

            ScrollView {
                VStack(spacing: 20) {
                    // Message Text Input
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Message Text")
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        TextField("Enter message", text: $customMessage)
                            .textFieldStyle(.roundedBorder)
                            .padding(.vertical, 4)
                    }

                    Divider()

                    // Font Selection
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Font")
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(curatedFonts, id: \.0) { displayName, fontName in
                                fontButton(displayName, fontName)
                            }
                        }

                        if showMoreFonts {
                            VStack(spacing: 8) {
                                Divider()
                                Picker("Additional Fonts", selection: $messageFont) {
                                    ForEach(additionalFonts, id: \.self) { font in
                                        Text(font).tag(font)
                                    }
                                }
                                .pickerStyle(.menu)
                            }
                        }

                        Button(action: { showMoreFonts.toggle() }) {
                            HStack {
                                Image(systemName: "plus.circle.fill")
                                Text(showMoreFonts ? "Hide More Fonts" : "More Fonts")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.accentColor)
                        }
                        .buttonStyle(.plain)
                    }

                    Divider()

                    // Color Selection
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Color")
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        BreakOverlayColorPalette(selectedColor: $messageColor)
                    }

                    Spacer()
                }
                .padding()
            }

            // Footer
            Button(action: { dismiss() }) {
                Text("Done")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(Color.accentColor)
                    .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .padding()
        }
        .frame(width: 340, height: 550)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(12)
    }

    @ViewBuilder
    private func fontButton(_ displayName: String, _ fontName: String) -> some View {
        Button(action: { messageFont = fontName }) {
            VStack(spacing: 4) {
                Text(customMessage.isEmpty ? "Message" : customMessage)
                    .lineLimit(1)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
                Text(displayName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(messageFont == fontName ? Color.accentColor.opacity(0.2) : Color.clear)
            .border(messageFont == fontName ? Color.accentColor : Color.clear, width: 2)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

    private var additionalFonts: [String] {
        [
            "Courier",
            "Helvetica",
            "Verdana",
            "Georgia",
            "Trebuchet MS",
            "Comic Sans MS",
            "Impact",
            "Palatino",
            "Garamond",
            "Monaco"
        ]
    }
}

#Preview {
    @State var message = "Time to take a break"
    @State var font = "San Francisco"
    @State var color = Color.accentColor

    return BreakOverlayMessageEditor(
        customMessage: $message,
        messageFont: $font,
        messageColor: $color
    )
    .padding()
}
