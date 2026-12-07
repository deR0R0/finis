import Foundation

public protocol RewardPolicy: Sendable {
    func coins(forFocusedDuration duration: TimeInterval) -> Int
}

public struct QuadraticRewardPolicy: RewardPolicy {
    public let coinsPerHourSquared: Double

    public init(coinsPerHourSquared: Double = 100) {
        self.coinsPerHourSquared = coinsPerHourSquared
    }

    public func coins(forFocusedDuration duration: TimeInterval) -> Int {
        let hours = max(0, duration) / 3_600
        return Int((coinsPerHourSquared * hours * hours).rounded(.down))
    }
}
