import Foundation

public struct FocusSession: Codable, Equatable, Sendable {
    public let id: UUID
    public let startedAt: Date
    public let plannedDuration: TimeInterval
    /// The collectible the session is focused with; `nil` for sessions saved before
    /// collectibles existed, which fall back to the starter.
    public let collectible: CollectibleID?

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        plannedDuration: TimeInterval,
        collectible: CollectibleID? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.plannedDuration = plannedDuration
        self.collectible = collectible
    }

    public var endsAt: Date {
        startedAt.addingTimeInterval(plannedDuration)
    }

    public func remaining(at date: Date) -> TimeInterval {
        max(0, endsAt.timeIntervalSince(date))
    }

    public func progress(at date: Date) -> Double {
        guard plannedDuration > 0 else { return 1 }
        let elapsed = date.timeIntervalSince(startedAt)
        return min(1, max(0, elapsed / plannedDuration))
    }

    public func isComplete(at date: Date) -> Bool {
        remaining(at: date) == 0
    }
}
