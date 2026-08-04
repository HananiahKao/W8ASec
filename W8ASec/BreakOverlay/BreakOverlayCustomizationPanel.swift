import SwiftUI

struct BreakOverlayCustomizationPanel: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    @State private var isExpanded = true

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Button(action: { isExpanded.toggle() }) {
                    Image(systemName: isExpanded ? "minus.circle" : "plus.circle")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)

                Text("Customize")
                    .font(.system(size: 13, weight: .semibold))

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if isExpanded {
                // Background Style Selector (placeholder)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Background")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)

                    HStack(spacing: 8) {
                        Text("[Background controls will go here]")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    }
                }
                .padding(12)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(6)

                // Progress Bar Controls (placeholder)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Progress Bar")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)

                    HStack(spacing: 8) {
                        Text("[Progress bar controls will go here]")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    }
                }
                .padding(12)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(6)

                // Done Button
                Button(action: {}) {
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
        }
        .padding(12)
        .background(Color(.controlBackgroundColor))
        .cornerRadius(8)
        .frame(width: 280)
    }
}

#Preview {
    @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayCustomizationPanel(settings: $settings)
}
