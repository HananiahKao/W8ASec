import SwiftUI

struct BreakOverlayPreviewView: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    @State private var showCountdownEditor = false
    @State private var showMessageEditor = false

    // Live (uncommitted) gesture state. These reset to their default the
    // instant the gesture ends; `settings` is only written in `onEnded`, so
    // a drag/pinch always scales from a fixed baseline instead of compounding
    // against a value it is itself mutating mid-gesture (the root cause of
    // C1/C2).
    @GestureState private var dragTranslation: CGSize = .zero
    @GestureState private var pinchMagnification: CGFloat = 1.0

    /// `countdownPositionX/Y` are stored as a 0...1 fraction of the preview
    /// area's own bounds (not the physical screen): 0 is the leading/top
    /// edge, 1 is the trailing/bottom edge, 0.5 is centered. The countdown
    /// timer is positioned with `.position()` (absolute placement within the
    /// ZStack) rather than `.offset()` from its layout position, so this
    /// fraction maps directly to on-screen placement within the preview.
    var body: some View {
        GeometryReader { proxy in
            let liveFraction = BreakOverlayMath.positionFraction(
                committed: (settings.countdownPositionX, settings.countdownPositionY),
                translation: dragTranslation,
                in: proxy.size
            )
            let liveSize = BreakOverlayMath.scaledSize(
                base: settings.countdownSize,
                magnification: pinchMagnification
            )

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
                        .font(settings.resolvedFont(name: settings.messageFont, size: 18))
                        .foregroundColor(settings.messageColor)
                        .onTapGesture {
                            showMessageEditor = true
                        }
                        .onHover { hovering in
                            if hovering {
                                NSCursor.pointingHand.set()
                            } else {
                                NSCursor.arrow.set()
                            }
                        }
                        .sheet(isPresented: $showMessageEditor) {
                            BreakOverlayMessageEditor(
                                customMessage: $settings.customMessage,
                                messageFont: $settings.messageFont,
                                messageColor: $settings.messageColor
                            )
                        }

                    // Progress bar
                    progressBarView()
                        .padding(40)

                    Spacer()
                }

                // Countdown timer (draggable, resizable, & clickable to edit).
                // Positioned absolutely within the ZStack/preview bounds, not
                // inside the VStack's layout flow.
                // IMPORTANT: all interaction modifiers (.gesture, .onTapGesture,
                // .onHover) must be attached BEFORE .position(). .position()
                // returns a view that takes all offered space with its child
                // centered at the given point — any modifier chained after it
                // applies to that full-size wrapper, not to the glyphs. Attaching
                // interaction after .position() would make the countdown's tap/
                // drag/hover targets cover the entire preview, silently stealing
                // the message text's tap gesture underneath it.
                Text("5:00")
                    .font(settings.resolvedFont(name: settings.countdownFont, size: liveSize))
                    .foregroundColor(settings.countdownColor)
                    .gesture(
                        SimultaneousGesture(
                            DragGesture(coordinateSpace: .named("preview"))
                                .updating($dragTranslation) { value, state, _ in
                                    state = value.translation
                                }
                                .onEnded { value in
                                    let final = BreakOverlayMath.positionFraction(
                                        committed: (settings.countdownPositionX, settings.countdownPositionY),
                                        translation: value.translation,
                                        in: proxy.size
                                    )
                                    settings.countdownPositionX = final.x
                                    settings.countdownPositionY = final.y
                                },
                            MagnifyGesture()
                                .updating($pinchMagnification) { value, state, _ in
                                    state = value.magnification
                                }
                                .onEnded { value in
                                    settings.countdownSize = BreakOverlayMath.scaledSize(
                                        base: settings.countdownSize,
                                        magnification: value.magnification
                                    )
                                }
                        )
                    )
                    .onTapGesture {
                        showCountdownEditor = true
                    }
                    .onHover { hovering in
                        if hovering {
                            NSCursor.openHand.set()
                        } else {
                            NSCursor.arrow.set()
                        }
                    }
                    .position(
                        x: CGFloat(liveFraction.x) * proxy.size.width,
                        y: CGFloat(liveFraction.y) * proxy.size.height
                    )
            }
            .coordinateSpace(.named("preview"))
        }
        .ignoresSafeArea()
        .onDisappear {
            // Guarantee the cursor is restored even if this view disappears
            // mid-hover (e.g. sheet presentation interrupts an onHover exit).
            NSCursor.arrow.set()
        }
        .sheet(isPresented: $showCountdownEditor) {
            BreakOverlayCountdownEditor(
                countdownFont: $settings.countdownFont,
                countdownSize: $settings.countdownSize,
                countdownColor: $settings.countdownColor
            )
        }
    }

    @ViewBuilder
    private func progressBarView() -> some View {
        switch settings.progressBarStyleEnum {
        case .bar:
            ProgressView(value: 0.5)
                .tint(settings.progressBarColor)
                .scaleEffect(x: 1, y: settings.progressBarThickness, anchor: .center)
        case .dualBar:
            VStack(spacing: 4) {
                ProgressView(value: 0.5)
                    .tint(settings.progressBarColor)
                    .scaleEffect(x: 1, y: settings.progressBarThickness, anchor: .center)
                ProgressView(value: 0.5)
                    .tint(settings.progressBarColor.opacity(0.5))
                    .scaleEffect(x: 1, y: settings.progressBarThickness, anchor: .center)
            }
        case .circular:
            ProgressView(value: 0.5)
                .progressViewStyle(.circular)
                .tint(settings.progressBarColor)
                .scaleEffect(settings.progressBarThickness)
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

#Preview {
    @Previewable @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayPreviewView(settings: $settings)
}
