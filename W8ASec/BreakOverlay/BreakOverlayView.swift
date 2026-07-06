import SwiftUI

struct BreakOverlayView: View {
    @State private var timeRemaining: Int = 300
    @State private var timer: Timer?
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 40) {
                Text("Time to take a break!")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)

                Text("\(timeRemaining / 60):\(String(format: "%02d", timeRemaining % 60))")
                    .font(.system(size: 80, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .monospacedDigit()

                Text("Hold spacebar to skip")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
            }
        }
        .onAppear {
            startTimer()
        }
        .onDisappear {
            stopTimer()
        }
        .onKeyPress(.space) {
            onDismiss()
            return .handled
        }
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
