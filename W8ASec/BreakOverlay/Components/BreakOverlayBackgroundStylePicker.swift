import SwiftUI

struct BreakOverlayBackgroundStylePicker: View {
    @Binding var selectedStyle: String

    let styles = BreakOverlayCustomizationSettings.BackgroundStyle.allCases

    var body: some View {
        HStack(spacing: 12) {
            ForEach(styles, id: \.rawValue) { style in
                Button(action: { selectedStyle = style.rawValue }) {
                    styleIcon(for: style)
                        .font(.system(size: 20))
                        .frame(width: 40, height: 40)
                        .background(selectedStyle == style.rawValue ? Color.accentColor.opacity(0.2) : Color.clear)
                        .border(selectedStyle == style.rawValue ? Color.accentColor : Color.clear, width: 2)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .help(style.rawValue.capitalized)
            }
            Spacer()
        }
    }

    @ViewBuilder
    private func styleIcon(for style: BreakOverlayCustomizationSettings.BackgroundStyle) -> some View {
        switch style {
        case .blur:
            Image(systemName: "drop.circle.fill")
                .foregroundColor(.blue)
        case .solid:
            Image(systemName: "square.fill")
                .foregroundColor(.gray)
        case .glass:
            Image(systemName: "hexagon.fill")
                .foregroundColor(.cyan)
        }
    }
}

#Preview {
    @State var style = "blur"
    return BreakOverlayBackgroundStylePicker(selectedStyle: $style)
        .padding()
}
