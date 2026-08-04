import SwiftUI

struct BreakCustomizationSettingsView: View {
    @State private var settings = BreakOverlayCustomizationSettings()

    var body: some View {
        ZStack {
            Color.gray.opacity(0.1).ignoresSafeArea()

            VStack {
                Text("Break Customization")
                    .font(.title2)
                    .padding()

                Text("(Customization UI will go here)")
                    .foregroundColor(.gray)

                Spacer()
            }
            .padding()
        }
    }
}

#Preview {
    BreakCustomizationSettingsView()
}
