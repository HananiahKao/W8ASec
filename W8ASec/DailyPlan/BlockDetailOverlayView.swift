import SwiftUI

/// Fixed-style, full-bleed overlay shown while a `.blocking` `TimeBlock` is in effect.
/// No countdown or skip affordance — the user cannot dismiss this directly; the overlay
/// controller swaps it out once the scheduler re-evaluates past the block's `endTime`.
struct BlockDetailOverlayView: View {
    let block: TimeBlock

    var body: some View {
        VStack(spacing: 20) {
            Text(block.title)
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Text(block.startTime.formatted(date: .complete, time: .omitted))
                .font(.title3)
                .foregroundStyle(.white.opacity(0.7))

            Text(timeRangeText)
                .font(.title2)
                .foregroundStyle(.white.opacity(0.9))
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }

    private var timeRangeText: String {
        let start = block.startTime.formatted(date: .omitted, time: .shortened)
        let end = block.endTime.formatted(date: .omitted, time: .shortened)
        return "\(start) – \(end)"
    }
}
