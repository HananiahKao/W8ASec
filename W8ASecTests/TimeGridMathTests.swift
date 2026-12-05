import Testing
import Foundation
@testable import W8ASec

struct TimeGridMathTests {
    @Test func midpointFractionSnapsToNoon() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        let result = TimeGridMath.time(forYFraction: 0.5, dayStart: dayStart, snappingToMinutes: 15)
        let expected = dayStart.addingTimeInterval(12 * 3600)
        #expect(abs(result.timeIntervalSince(expected)) < 1)
    }

    @Test func fractionSnapsToNearestFifteenMinutes() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        // 0.30208333 of a day = 7h15m10s -> should snap to 7h15m
        let result = TimeGridMath.time(forYFraction: 0.30208333, dayStart: dayStart, snappingToMinutes: 15)
        let expected = dayStart.addingTimeInterval(7 * 3600 + 15 * 60)
        #expect(abs(result.timeIntervalSince(expected)) < 1)
    }

    @Test func fractionIsClampedToWithinTheDay() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        let below = TimeGridMath.time(forYFraction: -0.5, dayStart: dayStart, snappingToMinutes: 15)
        let above = TimeGridMath.time(forYFraction: 1.5, dayStart: dayStart, snappingToMinutes: 15)
        #expect(below == dayStart)
        #expect(above == dayStart.addingTimeInterval(24 * 3600))
    }

    @Test func yFractionIsInverseOfTime() {
        let dayStart = Calendar.current.startOfDay(for: Date())
        let date = dayStart.addingTimeInterval(6 * 3600)
        #expect(abs(TimeGridMath.yFraction(for: date, dayStart: dayStart) - 0.25) < 0.0001)
    }
}
