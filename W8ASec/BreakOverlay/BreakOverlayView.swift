import SwiftUI

struct BreakOverlayView: View {
    @State private var timeRemaining: Int = 0
    @State private var timer: Timer?
    @State private var isHoldingSpace: Bool = false
    @State private var holdProgress: Double = 0
    @State private var spaceHoldTimer: Timer?
    @AppStorage("breakDurationMinutes") private var breakDurationMinutes: Int = 5
    @AppStorage("forceBreakEnabled") private var forceBreakEnabled: Bool = false
    @State private var settings = BreakOverlayCustomizationSettings()
    @Environment(\.colorScheme) var colorScheme
    let onDismiss: () -> Void
    private let holdDuration: Double = 2.0

    var body: some View {
        ZStack {
            Group {
                switch settings.backgroundStyleEnum {
                case .blur:
                    ZStack {
                        Color(.windowBackgroundColor)
                            .blur(radius: CGFloat(settings.blurIntensity * 20))

                        settings.backgroundColor
                            .opacity(settings.blurIntensity * 0.3)
                    }
                    .ignoresSafeArea()

                case .solid:
                    settings.backgroundColor
                        .ignoresSafeArea()

                case .glass:
                    settings.backgroundColor
                        .opacity(0.3)
                        .ignoresSafeArea()
                }
            }

            VStack(spacing: 40) {
                Text("Time to take a break!")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)

                VStack(spacing: 20) {
                    Text("\(timeRemaining / 60):\(String(format: "%02d", timeRemaining % 60))")
                        .font(.system(size: settings.countdownSize, weight: .bold, design: .monospaced))
                        .foregroundColor(
                            colorScheme == .dark
                                ? settings.countdownColor.opacity(0.9)
                                : settings.countdownColor
                        )
                        .monospacedDigit()
                        .offset(x: CGFloat((settings.countdownPositionX - 0.5) * 200),
                                y: CGFloat((settings.countdownPositionY - 0.5) * 200))

                    if timeRemaining <= 10 {
                        Text("Time's almost up!")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.red)
                    }
                }

                VStack(spacing: 12) {
                    if forceBreakEnabled {
                        Text("Force Break Mode — Cannot be skipped")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.yellow)
                    } else if isHoldingSpace {
                        ProgressView(value: Double(breakDurationMinutes * 60 - timeRemaining) / Double(breakDurationMinutes * 60), total: 1.0)
                            .tint(settings.progressBarColor)
                            .frame(width: 200)
                        Text("Keep holding...")
                            .font(.system(size: 14))
                            .foregroundColor(.yellow)
                    } else {
                        Text("Hold spacebar for 2 seconds to skip")
                            .font(.system(size: 14))
                            .foregroundColor(.gray)
                    }
                }
            }
        }
        .onAppear {
            timeRemaining = breakDurationMinutes * 60
            startTimer()
        }
        .onDisappear {
            stopTimer()
            spaceHoldTimer?.invalidate()
            spaceHoldTimer = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("BreakOverlaySpaceDown"))) { _ in
            handleSpaceDown()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("BreakOverlaySpaceUp"))) { _ in
            handleSpaceUp()
        }
    }


    private func handleSpaceDown() {
        guard !isHoldingSpace && !forceBreakEnabled else { return }
        isHoldingSpace = true
        holdProgress = 0

        let holdStartTime = Date()
        spaceHoldTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [self] _ in
            guard self.isHoldingSpace && !self.forceBreakEnabled else { return }

            let elapsed = Date().timeIntervalSince(holdStartTime)
            self.holdProgress = elapsed / self.holdDuration

            if elapsed >= self.holdDuration {
                self.spaceHoldTimer?.invalidate()
                self.spaceHoldTimer = nil
                self.handleSkip()
            }
        }
    }

    private func handleSpaceUp() {
        isHoldingSpace = false
        spaceHoldTimer?.invalidate()
        spaceHoldTimer = nil
    }

    private func handleSkip() {
        stopTimer()
        onDismiss()
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if timeRemaining > 0 {
                timeRemaining -= 1
            } else {
                stopTimer()
                onDismiss()
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

#Preview {
    BreakOverlayView(onDismiss: {})
}
