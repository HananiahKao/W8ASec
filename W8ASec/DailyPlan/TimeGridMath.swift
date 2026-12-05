import CoreGraphics
import Foundation

enum TimeGridMath {
    private static let secondsPerDay: Double = 86_400

    /// Converts a vertical fraction of the day (0...1, clamped) into a `Date`,
    /// snapped to the nearest `snappingToMinutes` interval.
    static func time(forYFraction fraction: CGFloat, dayStart: Date, snappingToMinutes: Int) -> Date {
        let clamped = min(max(Double(fraction), 0), 1)
        let rawSeconds = clamped * secondsPerDay
        let snapInterval = Double(max(snappingToMinutes, 1) * 60)
        let snappedSeconds = (rawSeconds / snapInterval).rounded() * snapInterval
        return dayStart.addingTimeInterval(min(snappedSeconds, secondsPerDay))
    }

    /// Inverse of `time(forYFraction:dayStart:snappingToMinutes:)`: the fraction of the day
    /// (0...1 for times within a 24-hour span) that `date` falls at, relative to `dayStart`.
    static func yFraction(for date: Date, dayStart: Date) -> CGFloat {
        CGFloat(date.timeIntervalSince(dayStart) / secondsPerDay)
    }
}
