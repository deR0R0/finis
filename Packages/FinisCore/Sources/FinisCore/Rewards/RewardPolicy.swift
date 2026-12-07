import Foundation

public protocol RewardPolicy: Sendable {
    func asteroids(forFocusedDuration duration: TimeInterval) -> Int
}

/// Awards ⌊k·t²⌋ asteroids for a session of t hours, so longer sessions pay off more.
public struct QuadraticRewardPolicy: RewardPolicy {
    public let asteroidsPerHourSquared: Double

    public init(asteroidsPerHourSquared: Double = 100) {
        self.asteroidsPerHourSquared = asteroidsPerHourSquared
    }

    public func asteroids(forFocusedDuration duration: TimeInterval) -> Int {
        let hours = max(0, duration) / 3_600
        return Int((asteroidsPerHourSquared * hours * hours).rounded(.down))
    }
}
