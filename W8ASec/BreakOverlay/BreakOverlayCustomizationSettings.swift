import SwiftUI

struct BreakOverlayCustomizationSettings {
    @AppStorage("breakOverlay_backgroundStyle") var backgroundStyle: String = "blur"
    @AppStorage("breakOverlay_blurIntensity") var blurIntensity: Double = 0.5
    @AppStorage("breakOverlay_backgroundColorHex") var backgroundColorHex: String = "#FFFFFF"

    @AppStorage("breakOverlay_countdownFont") var countdownFont: String = "San Francisco"
    @AppStorage("breakOverlay_countdownSize") var countdownSize: Double = 60
    @AppStorage("breakOverlay_countdownColorHex") var countdownColorHex: String = "accent"
    // NOTE: `didSet` re-fires on any assignment to the observed property,
    // including assignments made from inside `didSet` itself — even when the
    // new value is identical to the old one. Unconditionally reassigning the
    // clamped value here (without checking whether clamping actually changed
    // anything) recurses forever and crashes with a stack overflow the first
    // time an out-of-range value is set. Guard with an equality check so the
    // observer only reassigns (and re-triggers) when clamping truly changes
    // the value, which terminates after at most one extra pass.
    @AppStorage("breakOverlay_countdownPositionX") var countdownPositionX: Double = 0.5 {
        didSet {
            let clamped = countdownPositionX.clamped(to: 0...1)
            if clamped != countdownPositionX {
                countdownPositionX = clamped
            }
        }
    }
    @AppStorage("breakOverlay_countdownPositionY") var countdownPositionY: Double = 0.5 {
        didSet {
            let clamped = countdownPositionY.clamped(to: 0...1)
            if clamped != countdownPositionY {
                countdownPositionY = clamped
            }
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

    /// System font APIs report families (e.g. "Arial"), not full member/PostScript
    /// names (e.g. "ArialMT"). The curated font list uses family names, so
    /// validation must check `availableFontFamilies`, not `availableFonts`
    /// (which returns PostScript names and would reject nearly every curated
    /// font). "San Francisco" is not a real font family — it is SwiftUI's
    /// `.system` font — so it is special-cased as always valid.
    func validatedFont(_ fontName: String) -> String {
        if fontName == "San Francisco" {
            return fontName
        }
        let availableFamilies = NSFontManager.shared.availableFontFamilies
        return availableFamilies.contains(fontName) ? fontName : "San Francisco"
    }

    /// Resolves a curated font name + size into a SwiftUI `Font`, routing
    /// "San Francisco" through `.system` (it isn't a real font family) and
    /// everything else through `.custom`, falling back to `.system` if the
    /// requested font isn't actually installed.
    func resolvedFont(name: String, size: Double) -> Font {
        let validated = validatedFont(name)
        if validated == "San Francisco" {
            return .system(size: CGFloat(size))
        }
        return .custom(validated, size: CGFloat(size))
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

        // Round rather than truncate: converting Color -> NSColor -> sRGB can
        // land a hair below the intended value (e.g. 102/255 comes back as
        // 0.199999976...), and truncating with Int() would silently knock a
        // whole hex step off (101 instead of 102), breaking hex round-trips.
        let red = Int((calibrated.redComponent * 255).rounded())
        let green = Int((calibrated.greenComponent * 255).rounded())
        let blue = Int((calibrated.blueComponent * 255).rounded())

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
