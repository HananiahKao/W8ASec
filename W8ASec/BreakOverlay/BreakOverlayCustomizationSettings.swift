import SwiftUI

struct BreakOverlayCustomizationSettings {
    @AppStorage("breakOverlay_backgroundStyle") var backgroundStyle: String = "blur"
    @AppStorage("breakOverlay_blurIntensity") var blurIntensity: Double = 0.7
    @AppStorage("breakOverlay_backgroundColorHex") var backgroundColorHex: String = "accent"

    @AppStorage("breakOverlay_countdownFont") var countdownFont: String = "San Francisco"
    @AppStorage("breakOverlay_countdownSize") var countdownSize: Double = 60
    @AppStorage("breakOverlay_countdownColorHex") var countdownColorHex: String = "accent"
    @AppStorage("breakOverlay_countdownPositionX") var countdownPositionX: Double = 0.5 {
        didSet {
            countdownPositionX = countdownPositionX.clamped(to: 0...1)
        }
    }
    @AppStorage("breakOverlay_countdownPositionY") var countdownPositionY: Double = 0.5 {
        didSet {
            countdownPositionY = countdownPositionY.clamped(to: 0...1)
        }
    }

    @AppStorage("breakOverlay_customMessage") var customMessage: String = "Time to take a break"
    @AppStorage("breakOverlay_messageFont") var messageFont: String = "San Francisco"
    @AppStorage("breakOverlay_messageColorHex") var messageColorHex: String = "accent"

    @AppStorage("breakOverlay_progressBarStyle") var progressBarStyle: String = "bar"
    @AppStorage("breakOverlay_progressBarThickness") var progressBarThickness: Double = 2.0
    @AppStorage("breakOverlay_progressBarColorHex") var progressBarColorHex: String = "accent"

    // MARK: - Color Accessors

    var backgroundColor: Color {
        get { hexToColor(backgroundColorHex) }
        set { backgroundColorHex = colorToHex(newValue) }
    }

    var countdownColor: Color {
        get { hexToColor(countdownColorHex) }
        set { countdownColorHex = colorToHex(newValue) }
    }

    var messageColor: Color {
        get { hexToColor(messageColorHex) }
        set { messageColorHex = colorToHex(newValue) }
    }

    var progressBarColor: Color {
        get { hexToColor(progressBarColorHex) }
        set { progressBarColorHex = colorToHex(newValue) }
    }

    // MARK: - Helper Methods

    var countdownPosition: CGPoint {
        get { CGPoint(x: countdownPositionX, y: countdownPositionY) }
        set {
            countdownPositionX = newValue.x
            countdownPositionY = newValue.y
        }
    }

    func validatedFont(_ fontName: String) -> String {
        let availableFonts = NSFontManager.shared.availableFonts
        return availableFonts.contains(fontName) ? fontName : "San Francisco"
    }

    var backgroundStyleEnum: BackgroundStyle {
        BackgroundStyle(rawValue: backgroundStyle) ?? .blur
    }

    var progressBarStyleEnum: ProgressBarStyle {
        ProgressBarStyle(rawValue: progressBarStyle) ?? .bar
    }

    // MARK: - Color Conversion

    private func hexToColor(_ hex: String) -> Color {
        if hex == "accent" || hex.isEmpty {
            return .accentColor
        }

        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard hex.count == 6 else { return .accentColor }

        let scanner = Scanner(string: hex)
        var rgb: UInt64 = 0
        scanner.scanHexInt64(&rgb)

        let red = Double((rgb >> 16) & 0xFF) / 255.0
        let green = Double((rgb >> 8) & 0xFF) / 255.0
        let blue = Double(rgb & 0xFF) / 255.0

        return Color(red: red, green: green, blue: blue)
    }

    private func colorToHex(_ color: Color) -> String {
        if color == .accentColor {
            return "accent"
        }

        let nsColor = NSColor(color)
        guard let calibrated = nsColor.usingColorSpace(.sRGB) else {
            return "accent"
        }

        let red = Int(calibrated.redComponent * 255)
        let green = Int(calibrated.greenComponent * 255)
        let blue = Int(calibrated.blueComponent * 255)

        return String(format: "#%02X%02X%02X", red, green, blue)
    }

    enum BackgroundStyle: String, CaseIterable {
        case blur = "blur"
        case solid = "solid"
        case glass = "glass"
    }

    enum ProgressBarStyle: String, CaseIterable {
        case bar = "bar"
        case dualBar = "dualBar"
        case circular = "circular"
    }
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        return min(max(self, range.lowerBound), range.upperBound)
    }
}
