import SwiftUI

/// Shown while the scheduler reports `.gap` (no block covers the current time, but the day is
/// committed). Opens the real planner (as a child window of the overlay) instead of writing to
/// the live plan directly.
struct GapFillerOverlayView: View {
    let onOpenPlanner: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Text("Nothing planned right now")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(.white)
            Button("Open Planner", action: onOpenPlanner)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}
