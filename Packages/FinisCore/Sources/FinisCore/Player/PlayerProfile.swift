import Foundation

public struct PlayerProfile: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var coins: Int
    public var completedSessionCount: Int
    public var totalFocusedSeconds: TimeInterval
    public var activeSession: FocusSession?

    public init(
        schemaVersion: Int = 1,
        coins: Int = 0,
        completedSessionCount: Int = 0,
        totalFocusedSeconds: TimeInterval = 0,
        activeSession: FocusSession? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.coins = coins
        self.completedSessionCount = completedSessionCount
        self.totalFocusedSeconds = totalFocusedSeconds
        self.activeSession = activeSession
    }

    public mutating func record(_ outcome: SessionOutcome) {
        coins += outcome.coinsEarned
        completedSessionCount += 1
        totalFocusedSeconds += outcome.session.plannedDuration
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case coins
        case completedSessionCount
        case totalFocusedSeconds
        case activeSession
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try values.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        coins = try values.decodeIfPresent(Int.self, forKey: .coins) ?? 0
        completedSessionCount = try values.decodeIfPresent(Int.self, forKey: .completedSessionCount) ?? 0
        totalFocusedSeconds = try values.decodeIfPresent(TimeInterval.self, forKey: .totalFocusedSeconds) ?? 0
        activeSession = try values.decodeIfPresent(FocusSession.self, forKey: .activeSession)
    }
}
