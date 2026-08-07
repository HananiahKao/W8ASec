import SwiftUI

struct BreakOverlayColorPalette: View {
    @Binding var selectedColor: Color
    @State private var showMoreColors = false

    let curatedColors: [Color] = [
        .red,
        .orange,
        .yellow,
        .green,
        .blue,
        .purple
    ]

    var body: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(curatedColors, id: \.self) { color in
                    Button(action: { selectedColor = color }) {
                        Circle()
                            .fill(color)
                            .frame(height: 36)
                            .overlay(
                                Circle()
                                    .stroke(Color.white, lineWidth: isSelected(color) ? 3 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Color: \(colorName(color))")
                    .accessibilityHint(isSelected(color) ? "Selected" : "Select this color")
                }
            }

            Button(action: { showMoreColors.toggle() }) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("More Colors")
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.accentColor)
            }
            .buttonStyle(.plain)

            if showMoreColors {
                ColorPicker("Custom Color", selection: $selectedColor)
                    .font(.system(size: 12))
            }
        }
    }

    private func isSelected(_ color: Color) -> Bool {
        selectedColor == color
    }

    private func colorName(_ color: Color) -> String {
        if color == .red { return "Red" }
        if color == .orange { return "Orange" }
        if color == .yellow { return "Yellow" }
        if color == .green { return "Green" }
        if color == .blue { return "Blue" }
        if color == .purple { return "Purple" }
        return "Custom"
    }
}

#Preview {
    @State var color = Color.red
    return BreakOverlayColorPalette(selectedColor: $color)
        .padding()
}
