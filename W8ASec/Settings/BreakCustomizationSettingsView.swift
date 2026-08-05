import SwiftUI

struct BreakCustomizationSettingsView: View {
    @State private var settings = BreakOverlayCustomizationSettings()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Full-screen preview behind
            BreakOverlayPreviewView(settings: $settings)

            // Floating customization panel in top-right corner
            VStack(alignment: .trailing) {
                BreakOverlayCustomizationPanel(settings: $settings, onDone: {
                    dismiss()
                })
                .padding()

                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .ignoresSafeArea()
    }
}

#Preview {
    BreakCustomizationSettingsView()
}
