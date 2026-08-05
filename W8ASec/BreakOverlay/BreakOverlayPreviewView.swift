import SwiftUI

struct BreakOverlayPreviewView: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    @State private var showCountdownEditor = false
    @State private var showMessageEditor = false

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

                // Message text (clickable to edit)
                Text(settings.customMessage)
                    .font(settings.messageFont == "San Francisco"
                          ? .system(size: 18)
                          : .custom(settings.messageFont, size: 18))
                    .foregroundColor(settings.messageColor)
                    .onTapGesture {
                        showMessageEditor = true
                    }
                    .onHover { hovering in
                        if hovering {
                            NSCursor.pointingHand.push()
                        } else {
                            NSCursor.pop()
                        }
                    }
                    .sheet(isPresented: $showMessageEditor) {
                        BreakOverlayMessageEditor(
                            customMessage: $settings.customMessage,
                            messageFont: $settings.messageFont,
                            messageColor: $settings.messageColor
                        )
                    }

                // Countdown timer (draggable, resizable, & clickable to edit)
                Text("5:00")
                    .font(.custom(settings.validatedFont(settings.countdownFont), size: settings.countdownSize))
                    .foregroundColor(settings.countdownColor)
                    .offset(x: CGFloat((settings.countdownPositionX - 0.5) * 400),
                            y: CGFloat((settings.countdownPositionY - 0.5) * 400))
                    .gesture(
                        SimultaneousGesture(
                            DragGesture()
                                .onChanged { value in
                                    let screenBounds = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
                                    let newX = (value.location.x / screenBounds.width).clamped(to: 0...1)
                                    let newY = (value.location.y / screenBounds.height).clamped(to: 0...1)
                                    settings.countdownPositionX = newX
                                    settings.countdownPositionY = newY
                                },
                            MagnifyGesture()
                                .onChanged { value in
                                    let newSize = settings.countdownSize * Double(value.magnification)
                                    settings.countdownSize = newSize.clamped(to: 12...72)
                                }
                        )
                    )
                    .onTapGesture {
                        showCountdownEditor = true
                    }
                    .onHover { hovering in
                        if hovering {
                            NSCursor.openHand.push()
                        } else {
                            NSCursor.pop()
                        }
                    }

                // Progress bar (placeholder)
                ProgressView(value: 0.5)
                    .tint(settings.progressBarColor)
                    .padding(40)

                Spacer()
            }
        }
        .ignoresSafeArea()
        .sheet(isPresented: $showCountdownEditor) {
            BreakOverlayCountdownEditor(
                countdownFont: $settings.countdownFont,
                countdownSize: $settings.countdownSize,
                countdownColor: $settings.countdownColor
            )
        }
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

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        return min(max(self, range.lowerBound), range.upperBound)
    }
}

#Preview {
    @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayPreviewView(settings: $settings)
}
