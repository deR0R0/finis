import Foundation

public struct SessionOutcome: Codable, Equatable, Sendable {
    public let session: FocusSession
    public let completedAt: Date
    public let coinsEarned: Int

    public init(session: FocusSession, completedAt: Date, coinsEarned: Int) {
        self.session = session
        self.completedAt = completedAt
        self.coinsEarned = coinsEarned
    }
}
