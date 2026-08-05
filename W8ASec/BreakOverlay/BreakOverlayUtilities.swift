import Foundation
import SwiftUI
import AppKit

/// Shared numeric clamping utility used across BreakOverlay math (drag position,
/// pinch-to-resize, etc). Consolidated here to avoid duplicate definitions
/// (see review issue I4).
extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        return min(max(self, range.lowerBound), range.upperBound)
    }
}

/// Pure math helpers extracted from `BreakOverlayPreviewView`'s gesture
/// closures so they can be unit tested directly (see review issue I7).
/// None of these depend on SwiftUI gesture types — they take/return plain
/// values so tests don't need to simulate a live drag or pinch.
enum BreakOverlayMath {

    /// Computes the new 0...1 position fraction for the countdown timer given
    /// a *committed* fraction (the last value saved to settings) and a live
    /// drag `translation` (points moved since the drag started), relative to
    /// a `containerSize`. The result is clamped to 0...1 in both axes.
    ///
    /// `translation` is used (not `location`) specifically to avoid the
    /// coordinate-space bug in the original implementation: `location` is
    /// only meaningful if you know exactly which coordinate space it was
    /// reported in, whereas `translation` is always "distance moved since
    /// gesture start" regardless of coordinate space, so dividing it by the
    /// container size and adding it to the committed fraction is always
    /// correct.
    static func positionFraction(
        committed: (x: Double, y: Double),
        translation: CGSize,
        in containerSize: CGSize
    ) -> (x: Double, y: Double) {
        guard containerSize.width > 0, containerSize.height > 0 else {
            return (committed.x.clamped(to: 0...1), committed.y.clamped(to: 0...1))
        }
        let deltaX = Double(translation.width) / Double(containerSize.width)
        let deltaY = Double(translation.height) / Double(containerSize.height)
        let newX = (committed.x + deltaX).clamped(to: 0...1)
        let newY = (committed.y + deltaY).clamped(to: 0...1)
        return (newX, newY)
    }

    /// Computes the new countdown font size given a *base* size (the size in
    /// effect when the pinch gesture started) and a magnification factor.
    /// `magnification` from `MagnifyGesture` is cumulative from gesture
    /// start, so it must always be multiplied against the fixed `base`, never
    /// against the live/already-scaled size (that compounding is what made
    /// the original implementation exponential). Result is clamped to the
    /// 12...72pt range the countdown editor's slider allows.
    static func scaledSize(base: Double, magnification: CGFloat) -> Double {
        (base * Double(magnification)).clamped(to: 12...72)
    }

    /// Compares two `Color` values by their resolved sRGB components rather
    /// than `Color`'s own `Equatable` conformance, which fails once a color
    /// has round-tripped through hex string storage (e.g. `Color.red` != a
    /// `Color` reconstructed from "#FF0000" even though they render
    /// identically). This is what the palette's selection indicator should
    /// use to decide whether a swatch is the active color.
    static func isSameColor(_ a: Color, _ b: Color) -> Bool {
        guard let ca = NSColor(a).usingColorSpace(.sRGB),
              let cb = NSColor(b).usingColorSpace(.sRGB) else {
            return false
        }
        let epsilon: CGFloat = 0.004 // ~1/255, tolerant of hex round-trip rounding
        return abs(ca.redComponent - cb.redComponent) < epsilon &&
               abs(ca.greenComponent - cb.greenComponent) < epsilon &&
               abs(ca.blueComponent - cb.blueComponent) < epsilon
    }
}
