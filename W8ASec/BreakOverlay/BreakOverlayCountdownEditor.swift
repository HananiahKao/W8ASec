import SwiftUI

struct BreakOverlayCountdownEditor: View {
    @Binding var countdownFont: String
    @Binding var countdownSize: Double
    @Binding var countdownColor: Color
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
                Text("Countdown Timer Settings")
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
                                Picker("Additional Fonts", selection: $countdownFont) {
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

                    // Size Selection
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Size")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Spacer()
                            Text("\(Int(countdownSize))pt")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Slider(value: $countdownSize, in: 12...72, step: 1)

                        HStack(spacing: 12) {
                            Text("12")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("72")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }

                    Divider()

                    // Color Selection
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Color")
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        BreakOverlayColorPalette(selectedColor: $countdownColor)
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
        .frame(width: 340, height: 500)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(12)
    }

    @ViewBuilder
    private func fontButton(_ displayName: String, _ fontName: String) -> some View {
        Button(action: { countdownFont = fontName }) {
            VStack(spacing: 4) {
                Text("5:00")
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundColor(.primary)
                Text(displayName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(countdownFont == fontName ? Color.accentColor.opacity(0.2) : Color.clear)
            .border(countdownFont == fontName ? Color.accentColor : Color.clear, width: 2)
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
    @State var font = "San Francisco"
    @State var size = 60.0
    @State var color = Color.accentColor

    return BreakOverlayCountdownEditor(
        countdownFont: $font,
        countdownSize: $size,
        countdownColor: $color
    )
    .padding()
}
