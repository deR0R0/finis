import Foundation

public struct SessionDurationPolicy: Equatable, Sendable {
    public let minimum: TimeInterval
    public let maximum: TimeInterval
    public let step: TimeInterval

    public init(minimum: TimeInterval, maximum: TimeInterval, step: TimeInterval) {
        self.minimum = minimum
        self.maximum = maximum
        self.step = step
    }

    public static let standard = SessionDurationPolicy(
        minimum: 5 * 60,
        maximum: 180 * 60,
        step: 5 * 60
    )

    public static let debug = SessionDurationPolicy(
        minimum: 60,
        maximum: 180 * 60,
        step: 60
    )

    public func clamp(_ duration: TimeInterval) -> TimeInterval {
        let bounded = min(maximum, max(minimum, duration))
        guard step > 0 else { return bounded }
        let stepsFromMinimum = ((bounded - minimum) / step).rounded()
        return min(maximum, max(minimum, minimum + stepsFromMinimum * step))
    }

    public func contains(_ duration: TimeInterval) -> Bool {
        guard duration.isFinite, duration >= minimum, duration <= maximum else {
            return false
        }
        guard step > 0 else { return true }
        let stepsFromMinimum = (duration - minimum) / step
        return abs(stepsFromMinimum - stepsFromMinimum.rounded()) < 0.000_001
    }
}
