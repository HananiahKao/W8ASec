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
        .navigationTitle("Customize Break Overlay")
        .toolbar {
            // The floating panel already has its own "Done" button, but `.ignoresSafeArea()`
            // plus a full-screen preview sized for a real display can push it out of the actual
            // settings window's visible bounds — an explicit toolbar button is guaranteed to
            // render in the window's title bar regardless of what the preview content does.
            ToolbarItem(placement: .navigation) {
                Button {
                    dismiss()
                } label: {
                    Label("Back", systemImage: "chevron.left")
                }
            }
        }
    }
}

#Preview {
    BreakCustomizationSettingsView()
}
