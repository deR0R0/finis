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
        #expect(QuadraticRewardPolicy().asteroids(forFocusedDuration: duration) == expected)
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
    func timerAcceptsAnyPositiveDurationWhenNotEnforcingPolicy() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = FocusTimer(durationPolicy: .standard)

        #expect(throws: FocusTimerError.invalidDuration) {
            try timer.start(duration: 0, at: start, enforcesPolicy: false)
        }
        try timer.start(duration: 20, at: start, enforcesPolicy: false)
        guard case let .running(session) = timer.phase else {
            Issue.record("Expected a running session")
            return
        }
        #expect(session.plannedDuration == 20)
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
        let settle = { (session: FocusSession) in
            SessionOutcome(session: session, completedAt: start.addingTimeInterval(60), asteroidsEarned: 7)
        }
        #expect(timer.tick(at: start.addingTimeInterval(59), complete: settle) == nil)
        let outcome = timer.tick(at: start.addingTimeInterval(60), complete: settle)
        #expect(outcome?.asteroidsEarned == 7)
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
        let stores = TestStores()
        let engine = stores.makeFocusEngine(clock: clock)

        try engine.start(duration: 1_800)
        #expect(engine.profile.activeSession != nil)
        clock.advance(by: 1_800)
        let outcome = try engine.tick()

        #expect(outcome?.asteroidsEarned == 25)
        #expect(engine.profile.asteroids == 25)
        #expect(engine.profile.completedSessionCount == 1)
        #expect(engine.profile.totalFocusedSeconds == 1_800)
        #expect(engine.profile.activeSession == nil)
        #expect(stores.profileRepository.load() == engine.profile)
        #expect(stores.history.records.map(\.asteroidsEarned) == [25])
        #expect(stores.historyRepository.load() == stores.history.records)
    }

    @Test
    @MainActor
    func engineRestoresRunningSessionFromSharedStore() throws {
        let clock = MutableDateProvider(Date(timeIntervalSince1970: 1_000))
        let stores = TestStores()
        let first = stores.makeFocusEngine(clock: clock)
        try first.start(duration: 60)

        let second = stores.reopened().makeFocusEngine(clock: clock)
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
        let stores = TestStores()
        let first = stores.makeFocusEngine(clock: clock)
        try first.start(duration: 1_800)
        clock.advance(by: 1_800)

        let reopened = stores.reopened()
        let restored = reopened.makeFocusEngine(clock: clock)

        #expect(restored.profile.asteroids == 25)
        #expect(restored.profile.completedSessionCount == 1)
        #expect(restored.profile.activeSession == nil)
        #expect(reopened.history.records.count == 1)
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
        let stores = TestStores()
        let engine = stores.makeFocusEngine(clock: clock)
        try engine.start(duration: 60)
        try engine.abandon()

        #expect(engine.profile.asteroids == 0)
        #expect(engine.profile.activeSession == nil)
        #expect(stores.profileRepository.load().activeSession == nil)
        #expect(stores.history.records.isEmpty)
        if case .abandoned = engine.phase {
            #expect(true)
        } else {
            Issue.record("Expected an abandoned phase")
        }
    }

    @Test
    @MainActor
    func engineProjectsAsteroidsWithItsRewardPolicy() {
        let engine = TestStores().makeFocusEngine(clock: MutableDateProvider(Date(timeIntervalSince1970: 0)))

        #expect(engine.projectedAsteroids(forDuration: 3_600) == 100)
        #expect(engine.profile.asteroids == 0)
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

