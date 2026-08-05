import SwiftUI

struct BreakOverlayCustomizationPanel: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    @State private var isExpanded = true
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Button(action: { isExpanded.toggle() }) {
                    Image(systemName: isExpanded ? "minus.circle" : "plus.circle")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Toggle panel")
                .accessibilityHint("Minimize or expand customization panel")

                Text("Customize")
                    .font(.system(size: 13, weight: .semibold))

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if isExpanded {
                // Background Style Selector
                VStack(alignment: .leading, spacing: 8) {
                    Text("Background")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)

                    BreakOverlayBackgroundStylePicker(selectedStyle: $settings.backgroundStyle)
                }
                .padding(12)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(6)

                // Blur Intensity Slider
                if settings.backgroundStyle == "blur" {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Blur")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.gray)

                            Spacer()

                            Text(String(format: "%.0f%%", settings.blurIntensity * 100))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.gray)
                        }

                        Slider(value: $settings.blurIntensity, in: 0.0...1.0)
                            .tint(.accentColor)
                    }
                    .padding(12)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.black.opacity(0.3),
                                Color.clear
                            ]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(6)
                }

                // Color Palette
                VStack(alignment: .leading, spacing: 8) {
                    Text("Color")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)

                    BreakOverlayColorPalette(selectedColor: $settings.backgroundColor)
                }
                .padding(12)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(6)

                // Progress Bar Style Selector
                VStack(alignment: .leading, spacing: 8) {
                    Text("Progress Bar Style")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)

                    BreakOverlayProgressBarStylePicker(selectedStyle: $settings.progressBarStyle)
                }
                .padding(12)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(6)

                // Progress Bar Thickness
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Thickness")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.gray)

                        Spacer()

                        HStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 0.5)
                                .fill(Color.gray)
                                .frame(width: 8, height: CGFloat(settings.progressBarThickness * 2))
                        }
                        .frame(width: 20)
                    }

                    Slider(value: $settings.progressBarThickness, in: 1.0...3.0)
                        .tint(.accentColor)
                }
                .padding(12)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(6)

            }

            // Done Button (always visible)
            Button(action: { onDone() }) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Done")
                }
                .font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .foregroundColor(.white)
                .background(Color.accentColor)
                .cornerRadius(6)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(Color(.controlBackgroundColor))
        .cornerRadius(8)
        .frame(minWidth: 280)
    }
}

#Preview {
    @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayCustomizationPanel(settings: $settings, onDone: {})
}
