import SwiftUI

struct BreakOverlayProgressBarStylePicker: View {
    @Binding var selectedStyle: String

    let styles = BreakOverlayCustomizationSettings.ProgressBarStyle.allCases

    var body: some View {
        HStack(spacing: 12) {
            ForEach(styles, id: \.rawValue) { style in
                Button(action: { selectedStyle = style.rawValue }) {
                    progressBarPreview(for: style)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(selectedStyle == style.rawValue ? Color.accentColor.opacity(0.2) : Color.clear)
                        .border(selectedStyle == style.rawValue ? Color.accentColor : Color.clear, width: 2)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .help(style.rawValue.capitalized)
            }
        }
    }

    @ViewBuilder
    private func progressBarPreview(for style: BreakOverlayCustomizationSettings.ProgressBarStyle) -> some View {
        VStack(alignment: .center, spacing: 4) {
            switch style {
            case .bar:
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor)
                    .frame(height: 4)
                    .padding(.horizontal, 8)

            case .dualBar:
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor)
                        .frame(height: 4)

                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor)
                        .frame(height: 4)
                }
                .padding(.horizontal, 8)

            case .circular:
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.3), lineWidth: 2)

                    Circle()
                        .trim(from: 0, to: 0.6)
                        .stroke(Color.accentColor, lineWidth: 2)
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 24, height: 24)
            }

            Text(style.rawValue.capitalized)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.gray)
        }
    }
}

#Preview {
    @State var style = "bar"
    return BreakOverlayProgressBarStylePicker(selectedStyle: $style)
        .padding()
}
