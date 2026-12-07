import Foundation
import FinisCore
import Testing

@Suite
struct FinisCoreTests {
    @Test(arguments: [
        (-3_600.0, 0),
        (0.0, 0),
        (1_800.0, 25),
        (3_600.0, 100),
        (7_200.0, 400),
        (1_500.0, 17)
    ])
    func quadraticRewardValues(duration: TimeInterval, expected: Int) {
        #expect(QuadraticRewardPolicy().coins(forFocusedDuration: duration) == expected)
    }

    @Test
    func sessionProgressAndRemainingAreClamped() {
        let start = Date(timeIntervalSince1970: 1_000)
        let session = FocusSession(startedAt: start, plannedDuration: 100)

        #expect(session.remaining(at: start.addingTimeInterval(-20)) == 120)
        #expect(session.progress(at: start.addingTimeInterval(-20)) == 0)
        #expect(session.remaining(at: start.addingTimeInterval(40)) == 60)
        #expect(session.progress(at: start.addingTimeInterval(40)) == 0.4)
        #expect(session.remaining(at: start.addingTimeInterval(120)) == 0)
        #expect(session.progress(at: start.addingTimeInterval(120)) == 1)
        #expect(session.isComplete(at: start.addingTimeInterval(100)))
    }

    @Test
    func timerTransitionsAndValidatesDuration() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = FocusTimer(durationPolicy: .debug)

        #expect(throws: FocusTimerError.invalidDuration) {
            try timer.start(duration: 90, at: start)
        }
        try timer.start(duration: 60, at: start)
        #expect(throws: FocusTimerError.alreadyRunning) {
            try timer.start(duration: 60, at: start)
        }
        #expect(timer.tick(at: start.addingTimeInterval(59), rewardPolicy: QuadraticRewardPolicy()) == nil)
        let outcome = timer.tick(at: start.addingTimeInterval(60), rewardPolicy: QuadraticRewardPolicy())
        #expect(outcome?.coinsEarned == 0)
        if case .completed = timer.phase {
            #expect(true)
        } else {
            Issue.record("Expected a completed phase")
        }
        timer.reset()
        #expect(timer.phase == .idle)
    }

    @Test
    @MainActor
    func engineCompletesRewardsAndPersists() throws {
        let date = Date(timeIntervalSince1970: 1_000)
        let clock = MutableDateProvider(date)
        let store = InMemoryKeyValueStore()
        let repository = CodableRepository(store: store, key: "profile", defaultValue: PlayerProfile())
        let engine = FocusEngine(
            profileRepository: repository,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )

        try engine.start(duration: 1_800)
        #expect(engine.profile.activeSession != nil)
        clock.advance(by: 1_800)
        let outcome = try engine.tick()

        #expect(outcome?.coinsEarned == 25)
        #expect(engine.profile.coins == 25)
        #expect(engine.profile.completedSessionCount == 1)
        #expect(engine.profile.totalFocusedSeconds == 1_800)
        #expect(engine.profile.activeSession == nil)
        #expect(repository.load() == engine.profile)
    }

    @Test
    @MainActor
    func engineRestoresRunningSessionFromSharedStore() throws {
        let clock = MutableDateProvider(Date(timeIntervalSince1970: 1_000))
        let store = InMemoryKeyValueStore()
        let repository = CodableRepository(store: store, key: "profile", defaultValue: PlayerProfile())
        let first = FocusEngine(
            profileRepository: repository,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )
        try first.start(duration: 60)

        let second = FocusEngine(
            profileRepository: repository,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )
        if case .running = second.phase {
            #expect(second.profile.activeSession != nil)
        } else {
            Issue.record("Expected the active session to be restored")
        }
    }

    @Test
    @MainActor
    func engineCompletesSessionThatEndedWhileClosed() throws {
        let clock = MutableDateProvider(Date(timeIntervalSince1970: 1_000))
        let store = InMemoryKeyValueStore()
        let repository = CodableRepository(store: store, key: "profile", defaultValue: PlayerProfile())
        let first = FocusEngine(
            profileRepository: repository,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )
        try first.start(duration: 1_800)
        clock.advance(by: 1_800)

        let restored = FocusEngine(
            profileRepository: repository,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )

        #expect(restored.profile.coins == 25)
        #expect(restored.profile.completedSessionCount == 1)
        #expect(restored.profile.activeSession == nil)
        if case .completed = restored.phase {
            #expect(true)
        } else {
            Issue.record("Expected the session to complete during restoration")
        }
    }

    @Test
    @MainActor
    func abandonAwardsNothingAndClearsActiveSession() throws {
        let clock = MutableDateProvider(Date(timeIntervalSince1970: 1_000))
        let store = InMemoryKeyValueStore()
        let repository = CodableRepository(store: store, key: "profile", defaultValue: PlayerProfile())
        let engine = FocusEngine(
            profileRepository: repository,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )
        try engine.start(duration: 60)
        try engine.abandon()

        #expect(engine.profile.coins == 0)
        #expect(engine.profile.activeSession == nil)
        #expect(repository.load().activeSession == nil)
        if case .abandoned = engine.phase {
            #expect(true)
        } else {
            Issue.record("Expected an abandoned phase")
        }
    }

    @Test
    @MainActor
    func engineProjectsCoinsWithItsRewardPolicy() {
        let engine = FocusEngine(
            profileRepository: CodableRepository(store: InMemoryKeyValueStore(), key: "profile", defaultValue: PlayerProfile()),
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: MutableDateProvider(Date(timeIntervalSince1970: 0))
        )

        #expect(engine.projectedCoins(forDuration: 3_600) == 100)
        #expect(engine.profile.coins == 0)
    }

    @Test
    func repositoryFallsBackWhenDataIsCorrupt() {
        let store = InMemoryKeyValueStore()
        store.set(Data("not json".utf8), forKey: "settings")
        let defaults = AppSettings(defaultSessionDuration: 900, twinklingStars: false)
        let repository = CodableRepository(store: store, key: "settings", defaultValue: defaults)

        #expect(repository.load() == defaults)
    }

    @Test
    func settingsDecodeLegacyAndMissingFieldsWithDefaults() throws {
        let legacy = try JSONDecoder().decode(
            AppSettings.self,
            from: Data(#"{"theme":"dark","defaultSessionDuration":900}"#.utf8)
        )
        #expect(legacy == AppSettings(defaultSessionDuration: 900, twinklingStars: true))

        let empty = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        #expect(empty == AppSettings())
    }

    @Test
    func settingsRoundTripTwinklingStars() throws {
        let settings = AppSettings(defaultSessionDuration: 600, twinklingStars: false)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))

        #expect(decoded == settings)
        #expect(!decoded.twinklingStars)
    }

    @Test
    func profileDecodesMissingFieldsWithDefaults() throws {
        let profile = try JSONDecoder().decode(PlayerProfile.self, from: Data(#"{"coins":12}"#.utf8))

        #expect(profile.schemaVersion == 1)
        #expect(profile.coins == 12)
        #expect(profile.completedSessionCount == 0)
        #expect(profile.totalFocusedSeconds == 0)
        #expect(profile.activeSession == nil)
    }

    @Test
    func catalogHasTwentyFiveUniquePlanets() {
        let ids = PlanetCatalog.all.map(\.id)

        #expect(ids.count == 25)
        #expect(Set(ids).count == ids.count)
    }

    @Test
    func catalogImageryMatchesKind() {
        let exoplanets = PlanetCatalog.all.filter { $0.kind == .exoplanet }

        #expect(PlanetCatalog.all.filter { $0.imagery == .photographic }.count == 20)
        #expect(exoplanets.count == 5)
        #expect(exoplanets.allSatisfy { $0.rarity == .legendary && $0.imagery == .artistConcept })
    }

    @Test
    func catalogLooksUpPlanetsByID() {
        #expect(PlanetCatalog.planet(.saturn)?.name == "Saturn")
        #expect(PlanetCatalog.planet(.io)?.parent == "Jupiter")
        #expect(PlanetCatalog.planet(PlanetID(rawValue: "vulcan")) == nil)
        #expect(PlanetCatalog.all.allSatisfy { PlanetCatalog.planet($0.id) == $0 })
    }
}

private final class MutableDateProvider: DateProvider, @unchecked Sendable {
    private let lock = NSLock()
    private var date: Date

    init(_ date: Date) {
        self.date = date
    }

    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return date
    }

    func advance(by interval: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        date.addTimeInterval(interval)
    }
}
