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
        #expect(outcome?.asteroidsEarned == 0)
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
            playerStore: PlayerStore(repository: repository),
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )

        try engine.start(duration: 1_800)
        #expect(engine.profile.activeSession != nil)
        clock.advance(by: 1_800)
        let outcome = try engine.tick()

        #expect(outcome?.asteroidsEarned == 25)
        #expect(engine.profile.asteroids == 25)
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
            playerStore: PlayerStore(repository: repository),
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )
        try first.start(duration: 60)

        let second = FocusEngine(
            playerStore: PlayerStore(repository: repository),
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
            playerStore: PlayerStore(repository: repository),
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )
        try first.start(duration: 1_800)
        clock.advance(by: 1_800)

        let restored = FocusEngine(
            playerStore: PlayerStore(repository: repository),
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )

        #expect(restored.profile.asteroids == 25)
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
            playerStore: PlayerStore(repository: repository),
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )
        try engine.start(duration: 60)
        try engine.abandon()

        #expect(engine.profile.asteroids == 0)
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
    func engineProjectsAsteroidsWithItsRewardPolicy() {
        let engine = FocusEngine(
            playerStore: PlayerStore(repository: CodableRepository(store: InMemoryKeyValueStore(), key: "profile", defaultValue: PlayerProfile())),
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: MutableDateProvider(Date(timeIntervalSince1970: 0))
        )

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
    func profileDecodesMissingFieldsWithDefaults() throws {
        let profile = try JSONDecoder().decode(PlayerProfile.self, from: Data("{}".utf8))

        #expect(profile.schemaVersion == 1)
        #expect(profile.asteroids == 0)
        #expect(profile.completedSessionCount == 0)
        #expect(profile.totalFocusedSeconds == 0)
        #expect(profile.activeSession == nil)
        #expect(profile.ownedPlanets.map(\.id) == [.earth])
        #expect(profile.focusPlanet == .earth)
    }

    @Test
    func profileDecodesLegacyCoinsAsAsteroids() throws {
        let profile = try JSONDecoder().decode(PlayerProfile.self, from: Data(#"{"coins":12,"completedSessionCount":3}"#.utf8))

        #expect(profile.asteroids == 12)
        #expect(profile.completedSessionCount == 3)
        #expect(profile.owns(.earth))
        let reencoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(profile)) as? [String: Any]
        #expect(reencoded?["asteroids"] as? Int == 12)
        #expect(reencoded?["coins"] == nil)
    }

    @Test
    func profileDecodingDropsDuplicatesAndValidatesFocusPlanet() throws {
        let json = #"{"ownedPlanets":[{"id":"mars","unlockedAt":0},{"id":"mars","unlockedAt":5}],"focusPlanet":"saturn"}"#
        let profile = try JSONDecoder().decode(PlayerProfile.self, from: Data(json.utf8))

        #expect(profile.ownedPlanets.map(\.id) == [.earth, .mars])
        #expect(profile.focusPlanet == .earth)
    }

    @Test
    func profileRejectsDuplicateUnlocksAndUnownedFocus() {
        var profile = PlayerProfile()
        let date = Date(timeIntervalSince1970: 10)

        let unlocks = [
            profile.unlock(.earth, at: date),
            profile.unlock(.mars, at: date),
            profile.unlock(.mars, at: date),
            profile.unlock(PlanetID(rawValue: "vulcan"), at: date)
        ]
        #expect(unlocks == [false, true, false, false])
        #expect(profile.ownedPlanets.map(\.id) == [.earth, .mars])
        let focusChanges = [profile.setFocusPlanet(.saturn), profile.setFocusPlanet(.mars)]
        #expect(focusChanges == [false, true])
        #expect(profile.focusPlanet == .mars)
    }

    @Test
    @MainActor
    func storePersistsNotifiesAndGuardsFocusPlanet() throws {
        let repository = CodableRepository(store: InMemoryKeyValueStore(), key: "profile", defaultValue: PlayerProfile())
        let store = PlayerStore(repository: repository)
        var notified: [PlayerProfile] = []
        store.onChange = { notified.append($0) }

        #expect(throws: PlayerStoreError.planetNotOwned) {
            try store.setFocusPlanet(.saturn)
        }
        try store.update { $0.unlock(.saturn, at: Date(timeIntervalSince1970: 10)) }
        try store.setFocusPlanet(.saturn)

        #expect(store.profile.focusPlanet == .saturn)
        #expect(repository.load() == store.profile)
        #expect(notified.count == 2)
        #expect(notified.last == store.profile)
    }

    @Test
    func chestOddsSumToOneHundred() {
        for tier in ChestTier.allCases {
            #expect(tier.odds.values.reduce(0, +) == 100)
            #expect(Set(tier.odds.keys) == Set(PlanetRarity.allCases))
        }
        #expect(ChestTier.allCases.map(\.cost) == [175, 525, 1_400])
    }

    @Test
    func chestWeightsRenormalizeOverAvailableRarities() {
        #expect(ChestTier.deepSpaceVault.weights(available: [.common, .rare]) == [.rare: 30])
        #expect(ChestTier.expeditionCache.weights(available: [.epic, .legendary]) == [.epic: 20, .legendary: 5])
        #expect(ChestTier.supplyPod.weights(available: [.legendary]) == [.legendary: 1])
        #expect(ChestTier.deepSpaceVault.weights(available: [.common]) == [.common: 1])
    }

    @Test
    @MainActor
    func openingChestDeductsCostAndUnlocksPlanet() throws {
        let (store, engine) = makeChestEngine(asteroids: 600)

        let planet = try engine.open(.expeditionCache)

        #expect(planet != .earth)
        #expect(store.profile.asteroids == 75)
        #expect(store.profile.ownedPlanets.map(\.id) == [.earth, planet])
        #expect(store.profile.ownedPlanets.last?.unlockedAt == Date(timeIntervalSince1970: 1_000))
    }

    @Test
    @MainActor
    func insufficientAsteroidsLeavesProfileUnchanged() {
        let (store, engine) = makeChestEngine(asteroids: 174)
        let before = store.profile

        #expect(throws: ChestError.insufficientAsteroids) {
            try engine.open(.supplyPod)
        }
        #expect(store.profile == before)
    }

    @Test
    @MainActor
    func chestsNeverYieldOwnedPlanetsUntilCollectionIsComplete() throws {
        let (store, engine) = makeChestEngine(asteroids: 1_000_000)
        var opened: [PlanetID] = []

        for index in 0..<(PlanetCatalog.all.count - 1) {
            let before = store.profile
            let planet = try engine.open(ChestTier.allCases[index % ChestTier.allCases.count])
            #expect(!before.owns(planet))
            opened.append(planet)
        }

        #expect(Set(opened).count == opened.count)
        #expect(store.profile.isCollectionComplete)
        #expect(store.profile.ownedPlanets.count == PlanetCatalog.all.count)
        let before = store.profile
        #expect(throws: ChestError.collectionComplete) {
            try engine.open(.supplyPod)
        }
        #expect(store.profile == before)
    }

    @Test
    @MainActor
    func exhaustedRaritiesAreSkipped() throws {
        var profile = PlayerProfile(asteroids: 100_000)
        for planet in PlanetCatalog.all where planet.rarity != .rare {
            profile.unlock(planet.id, at: Date(timeIntervalSince1970: 0))
        }
        let (store, engine) = makeChestEngine(profile: profile)
        let rares = PlanetCatalog.all.filter { $0.rarity == .rare }

        for _ in rares {
            let planet = try engine.open(.supplyPod)
            #expect(PlanetCatalog.planet(planet)?.rarity == .rare)
        }
        #expect(store.profile.isCollectionComplete)
    }

    @Test
    @MainActor
    func zeroWeightRaritiesAreUsedOnlyAsFallback() throws {
        var profile = PlayerProfile(asteroids: 100_000)
        for planet in PlanetCatalog.all where planet.rarity != .legendary {
            profile.unlock(planet.id, at: Date(timeIntervalSince1970: 0))
        }
        let (_, engine) = makeChestEngine(profile: profile)

        let planet = try engine.open(.supplyPod)

        #expect(PlanetCatalog.planet(planet)?.rarity == .legendary)
    }

    @Test
    func chestDrawFollowsTierOdds() {
        var generator = SeededGenerator(seed: 7)
        var counts: [PlanetRarity: Int] = [:]
        for _ in 0..<4_000 {
            if let planet = ChestTier.expeditionCache.draw(from: PlanetCatalog.all, using: &generator) {
                counts[planet.rarity, default: 0] += 1
            }
        }

        #expect((1_300...1_500).contains(counts[.common] ?? 0))
        #expect((1_500...1_700).contains(counts[.rare] ?? 0))
        #expect((700...900).contains(counts[.epic] ?? 0))
        #expect((130...270).contains(counts[.legendary] ?? 0))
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

@MainActor
private func makeChestEngine(asteroids: Int) -> (PlayerStore, ChestEngine) {
    makeChestEngine(profile: PlayerProfile(asteroids: asteroids))
}

@MainActor
private func makeChestEngine(profile: PlayerProfile) -> (PlayerStore, ChestEngine) {
    let repository = CodableRepository(store: InMemoryKeyValueStore(), key: "profile", defaultValue: profile)
    let store = PlayerStore(repository: repository)
    let engine = ChestEngine(
        playerStore: store,
        dateProvider: MutableDateProvider(Date(timeIntervalSince1970: 1_000)),
        generator: SeededGenerator(seed: 42)
    )
    return (store, engine)
}

private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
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
