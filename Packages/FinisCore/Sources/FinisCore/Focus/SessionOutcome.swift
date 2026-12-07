import Foundation

public struct SessionOutcome: Codable, Equatable, Sendable {
    public let session: FocusSession
    public let completedAt: Date
    public let collectible: CollectibleID
    public let multiplier: Double
    public let asteroidsEarned: Int
    /// The session consumed the collectible's last use and it left the collection.
    public let collectibleRevoked: Bool

    public init(
        session: FocusSession,
        completedAt: Date,
        collectible: CollectibleID = .starter,
        multiplier: Double = 1,
        asteroidsEarned: Int,
        collectibleRevoked: Bool = false
    ) {
        self.session = session
        self.completedAt = completedAt
        self.collectible = collectible
        self.multiplier = multiplier
        self.asteroidsEarned = asteroidsEarned
        self.collectibleRevoked = collectibleRevoked
    }
}
