import Foundation
import FinisCore
import Testing

@Suite
struct HistoryTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Pacific/Auckland")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        Self.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func record(completedAt: Date, duration: TimeInterval = 1_500, asteroids: Int = 17) -> SessionRecord {
        SessionRecord(
            startedAt: completedAt.addingTimeInterval(-duration),
            completedAt: completedAt,
            duration: duration,
            collectible: .starter,
            multiplier: 1,
            asteroidsEarned: asteroids
        )
    }

    @Test
    func monthQueriesUseTheInjectedCalendar() {
        let records = [
            record(completedAt: date(2026, 3, 31, 23)),
            record(completedAt: date(2026, 4, 1, 0), duration: 3_600, asteroids: 100),
            record(completedAt: date(2026, 4, 30, 23), duration: 600, asteroids: 2),
            record(completedAt: date(2026, 5, 1, 0))
        ].shuffled()

        let april = records.records(inMonthOf: date(2026, 4, 15), calendar: Self.calendar)
        let summary = records.summary(inMonthOf: date(2026, 4, 15), calendar: Self.calendar)

        #expect(april.map(\.completedAt) == [date(2026, 4, 1, 0), date(2026, 4, 30, 23)])
        #expect(summary == SessionSummary(april))
        #expect(summary.sessionCount == 2)
        #expect(summary.focusedTime == 4_200)
        #expect(summary.asteroidsEarned == 102)
        #expect(records.records(inMonthOf: date(2026, 6, 1), calendar: Self.calendar).isEmpty)
        #expect(records.summary(inMonthOf: date(2026, 6, 1), calendar: Self.calendar).sessionCount == 0)

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        #expect(records.records(inMonthOf: date(2026, 4, 15), calendar: utc).map(\.completedAt) == [date(2026, 4, 30, 23), date(2026, 5, 1, 0)])
    }

    @Test
    @MainActor
    func storeAppendsInOrderDeduplicatesAndPersists() throws {
        let stores = TestStores()
        let late = record(completedAt: date(2026, 4, 20))
        let early = record(completedAt: date(2026, 4, 2))
        var notified = 0
        stores.history.onChange = { _ in notified += 1 }

        try stores.history.append(late)
        try stores.history.append(contentsOf: [early, late])
        try stores.history.append(early)

        #expect(stores.history.records == [early, late])
        #expect(notified == 2)
        #expect(stores.reopened().history.records == [early, late])
        #expect(stores.history.summary(inMonthOf: date(2026, 4, 1), calendar: Self.calendar).sessionCount == 2)

        try stores.history.removeAll()
        #expect(stores.reopened().history.records.isEmpty)
    }

    @Test
    @MainActor
    func recordMirrorsOutcome() throws {
        let goldenMars = CollectibleID(planet: .mars, variant: .golden)
        let session = FocusSession(startedAt: date(2026, 4, 2), plannedDuration: 1_800, collectible: goldenMars)
        let outcome = SessionOutcome(
            session: session,
            completedAt: date(2026, 4, 2, 13),
            collectible: goldenMars,
            multiplier: 2.25,
            asteroidsEarned: 56,
            collectibleRevoked: true
        )

        let record = SessionRecord(outcome)

        #expect(record.id == session.id)
        #expect(record.startedAt == session.startedAt)
        #expect(record.completedAt == outcome.completedAt)
        #expect(record.duration == 1_800)
        #expect(record.collectible == goldenMars)
        #expect(record.multiplier == 2.25)
        #expect(record.asteroidsEarned == 56)
    }

    @Test
    @MainActor
    func sessionInterruptedAfterHistorySaveIsRecordedOnce() throws {
        let clock = MutableDateProvider(Date(timeIntervalSince1970: 1_000))
        let stores = TestStores()
        let engine = stores.makeFocusEngine(clock: clock)
        try engine.start(duration: 1_800)
        clock.advance(by: 1_800)
        let session = try #require(engine.profile.activeSession)
        try stores.history.append(SessionRecord(SessionOutcome(session: session, completedAt: clock.now(), asteroidsEarned: 25)))

        let reopened = stores.reopened()
        _ = reopened.makeFocusEngine(clock: clock)

        #expect(reopened.history.records.count == 1)
        #expect(reopened.player.profile.completedSessionCount == 1)
        #expect(reopened.player.profile.asteroids == 25)
        #expect(reopened.player.profile.activeSession == nil)
    }

    @Test
    func recordDecodesMissingFieldsWithDefaults() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let record = try decoder.decode(
            SessionRecord.self,
            from: Data(#"{"id":"8C1D3E52-8E36-4A1D-9C8B-0F6B2B3B8E11","completedAt":"2026-04-02T10:00:00Z","duration":600}"#.utf8)
        )

        #expect(record.collectible == .starter)
        #expect(record.multiplier == 1)
        #expect(record.asteroidsEarned == 0)
        #expect(record.startedAt == record.completedAt.addingTimeInterval(-600))
    }
}
