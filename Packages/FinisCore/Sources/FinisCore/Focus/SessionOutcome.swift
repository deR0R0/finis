import Foundation

public struct SessionOutcome: Codable, Equatable, Sendable {
    public let session: FocusSession
    public let completedAt: Date
    public let asteroidsEarned: Int

    public init(session: FocusSession, completedAt: Date, asteroidsEarned: Int) {
        self.session = session
        self.completedAt = completedAt
        self.asteroidsEarned = asteroidsEarned
    }
}
