import SwiftUI

struct BreakOverlayPreviewView: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        ZStack {
            // Background layer
            backgroundView()

            VStack {
                Text("Preview")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding()

                Spacer()

                // Message text (placeholder)
                Text(settings.customMessage)
                    .font(.system(size: 18))
                    .foregroundColor(settings.messageColor)

                // Countdown timer (placeholder)
                Text("5:00")
                    .font(.system(size: 60, weight: .bold, design: .monospaced))
                    .foregroundColor(
                        colorScheme == .dark
                            ? settings.countdownColor.opacity(0.9)
                            : settings.countdownColor
                    )

                // Progress bar (placeholder)
                ProgressView(value: 0.5)
                    .tint(settings.progressBarColor)
                    .padding(40)

                Spacer()
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func backgroundView() -> some View {
        switch settings.backgroundStyleEnum {
        case .blur:
            BlurredBackgroundView(intensity: settings.blurIntensity, color: settings.backgroundColor)
        case .solid:
            settings.backgroundColor
                .ignoresSafeArea()
        case .glass:
            settings.backgroundColor
                .opacity(0.3)
                .ignoresSafeArea()
        }
    }
}

struct BlurredBackgroundView: View {
    let intensity: Double
    let color: Color

    var body: some View {
        ZStack {
            Color(.windowBackgroundColor)
                .blur(radius: CGFloat(intensity * 20))

            color
                .opacity(intensity * 0.3)
                .ignoresSafeArea()
        }
        .ignoresSafeArea()
    }
}

#Preview {
    @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayPreviewView(settings: $settings)
}
