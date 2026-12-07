import Foundation

/// A completed focus session, kept in the player's history.
public struct SessionRecord: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let startedAt: Date
    public let completedAt: Date
    public let duration: TimeInterval
    public let collectible: CollectibleID
    public let multiplier: Double
    public let asteroidsEarned: Int

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        completedAt: Date,
        duration: TimeInterval,
        collectible: CollectibleID,
        multiplier: Double,
        asteroidsEarned: Int
    ) {
        self.id = id
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.duration = duration
        self.collectible = collectible
        self.multiplier = multiplier
        self.asteroidsEarned = asteroidsEarned
    }

    public init(_ outcome: SessionOutcome) {
        self.init(
            id: outcome.session.id,
            startedAt: outcome.session.startedAt,
            completedAt: outcome.completedAt,
            duration: outcome.session.plannedDuration,
            collectible: outcome.collectible,
            multiplier: outcome.multiplier,
            asteroidsEarned: outcome.asteroidsEarned
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id, startedAt, completedAt, duration, collectible, multiplier, asteroidsEarned
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        completedAt = try values.decode(Date.self, forKey: .completedAt)
        duration = try values.decodeIfPresent(TimeInterval.self, forKey: .duration) ?? 0
        startedAt = try values.decodeIfPresent(Date.self, forKey: .startedAt) ?? completedAt.addingTimeInterval(-duration)
        collectible = (try? values.decodeIfPresent(CollectibleID.self, forKey: .collectible)) ?? .starter
        multiplier = try values.decodeIfPresent(Double.self, forKey: .multiplier) ?? 1
        asteroidsEarned = try values.decodeIfPresent(Int.self, forKey: .asteroidsEarned) ?? 0
    }
}

/// Totals over a set of sessions.
public struct SessionSummary: Equatable, Sendable {
    public let sessionCount: Int
    public let focusedTime: TimeInterval
    public let asteroidsEarned: Int

    public init(_ records: some Sequence<SessionRecord>) {
        var count = 0
        var time: TimeInterval = 0
        var asteroids = 0
        for record in records {
            count += 1
            time += record.duration
            asteroids += record.asteroidsEarned
        }
        sessionCount = count
        focusedTime = time
        asteroidsEarned = asteroids
    }
}

public extension Sequence<SessionRecord> {
    /// Sessions completed in the calendar month containing `date`, in chronological order.
    func records(inMonthOf date: Date, calendar: Calendar) -> [SessionRecord] {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return [] }
        return filter { month.start <= $0.completedAt && $0.completedAt < month.end }
            .sorted { $0.completedAt < $1.completedAt }
    }

    func summary(inMonthOf date: Date, calendar: Calendar) -> SessionSummary {
        SessionSummary(records(inMonthOf: date, calendar: calendar))
    }
}
