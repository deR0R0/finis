import Foundation
import FinisCore
import Testing

@Suite
struct CollectibleTests {
    private let date = Date(timeIntervalSince1970: 10)

    @Test
    func rarityDataIsGenerous() {
        #expect(PlanetRarity.allCases.map(\.startingUses) == [20, 15, 12, 10])
        #expect(PlanetRarity.allCases.map(\.multiplier) == [1.1, 1.25, 1.5, 2.0])
    }

    @Test
    func multiplierCombinesRarityAndVariant() {
        #expect(CollectibleID(planet: .mercury).multiplier == 1.1)
        #expect(CollectibleID(planet: .mars, variant: .golden).multiplier == 2.25)
        #expect(CollectibleID(planet: .io, variant: .eclipse).multiplier == 1.5)
        #expect(CollectibleID(planet: .kepler22b, variant: .golden).multiplier == 3.0)
        #expect(CollectibleID(planet: .earth, variant: .aurora).multiplier == 1.65)
    }

    @Test
    func starterIsUnlimitedAtOneTimes() {
        #expect(CollectibleID.starter == CollectibleID(planet: .earth, variant: .standard))
        #expect(CollectibleID.starter.multiplier == 1.0)
        #expect(CollectibleID.starter.startingUses == nil)
        #expect(CollectibleID(planet: .earth, variant: .frost).startingUses == 12)
    }

    @Test
    func catalogHasOneHundredFiftyUniqueCollectibles() {
        #expect(CollectibleID.all.count == 150)
        #expect(Set(CollectibleID.all).count == 150)
        #expect(CollectibleID.all.prefix(6).allSatisfy { $0.planet == .mercury })
    }

    @Test(arguments: [
        (1_500.0, 1.1, 18),
        (1_800.0, 1.5, 37),
        (3_600.0, 2.25, 225),
        (3_600.0, 1.65, 165),
        (1_800.0, 1.0, 25)
    ])
    func multipliedRewardRoundsDown(duration: TimeInterval, multiplier: Double, expected: Int) {
        #expect(QuadraticRewardPolicy().asteroids(forFocusedDuration: duration, multiplier: multiplier) == expected)
    }

    @Test
    func unlockGrantsStartingUsesAndNeverDuplicates() {
        var profile = PlayerProfile()
        let goldenMars = CollectibleID(planet: .mars, variant: .golden)

        let unlocks = [
            profile.unlock(.starter, at: date),
            profile.unlock(goldenMars, at: date),
            profile.unlock(goldenMars, at: date),
            profile.unlock(CollectibleID(planet: .mars), at: date),
            profile.unlock(CollectibleID(planet: PlanetID(rawValue: "vulcan")), at: date)
        ]

        #expect(unlocks == [false, true, false, true, false])
        #expect(profile.collectibles.map(\.id) == [.starter, goldenMars, CollectibleID(planet: .mars)])
        #expect(profile.owned(goldenMars)?.usesRemaining == 12)
        #expect(profile.owned(.starter)?.usesRemaining == nil)
        #expect(profile.ownedVariants(of: .mars).count == 2)
        #expect(profile.discoveredPlanets == [.earth, .mars])
    }

    @Test
    func focusMustBeOwned() {
        var profile = PlayerProfile()
        let frostIo = CollectibleID(planet: .io, variant: .frost)

        let before = profile.setFocus(frostIo)
        profile.unlock(frostIo, at: date)
        let after = profile.setFocus(frostIo)
        #expect([before, after] == [false, true])
        #expect(profile.focus == frostIo)
        #expect(profile.focusCollectible.id == frostIo)
    }

    @Test
    func completedSessionConsumesOneUseAndAppliesMultiplier() {
        let goldenMars = CollectibleID(planet: .mars, variant: .golden)
        var profile = PlayerProfile()
        profile.unlock(goldenMars, at: date)
        profile.setFocus(goldenMars)
        let session = FocusSession(startedAt: date, plannedDuration: 3_600, collectible: goldenMars)
        profile.activeSession = session

        let outcome = profile.completeSession(session, at: date.addingTimeInterval(3_600), rewardPolicy: QuadraticRewardPolicy())

        #expect(outcome.collectible == goldenMars)
        #expect(outcome.multiplier == 2.25)
        #expect(outcome.asteroidsEarned == 225)
        #expect(!outcome.collectibleRevoked)
        #expect(profile.owned(goldenMars)?.usesRemaining == 11)
        #expect(profile.asteroids == 225)
        #expect(profile.completedSessionCount == 1)
        #expect(profile.totalFocusedSeconds == 3_600)
        #expect(profile.activeSession == nil)
    }

    @Test
    func lastUseRevokesAndFocusFallsBackToStarter() {
        let goldenMars = CollectibleID(planet: .mars, variant: .golden)
        var profile = PlayerProfile()
        profile.unlock(goldenMars, at: date)
        profile.setFocus(goldenMars)
        let changed = profile.setUsesRemaining(1, for: goldenMars)
        #expect(changed)
        #expect(profile.focusCollectible.isLastUse)

        let session = FocusSession(startedAt: date, plannedDuration: 1_800, collectible: goldenMars)
        let outcome = profile.completeSession(session, at: date, rewardPolicy: QuadraticRewardPolicy())

        #expect(outcome.collectibleRevoked)
        #expect(outcome.asteroidsEarned == 56)
        #expect(!profile.owns(goldenMars))
        #expect(profile.focus == .starter)
        #expect(profile.hasDiscovered(.mars))
        #expect(profile.unownedCollectibles.contains(goldenMars))
        let unlockedAgain = profile.unlock(goldenMars, at: date)
        #expect(unlockedAgain)
        #expect(profile.owned(goldenMars)?.usesRemaining == 12)
    }

    @Test
    func starterIsNeverConsumedOrRevoked() {
        var profile = PlayerProfile()
        let session = FocusSession(startedAt: date, plannedDuration: 1_800, collectible: .starter)

        for _ in 0..<50 {
            let outcome = profile.completeSession(session, at: date, rewardPolicy: QuadraticRewardPolicy())
            #expect(outcome.multiplier == 1)
            #expect(!outcome.collectibleRevoked)
        }

        #expect(profile.owned(.starter)?.usesRemaining == nil)
        #expect(profile.asteroids == 50 * 25)
        let changed = profile.setUsesRemaining(1, for: .starter)
        #expect(!changed)
    }

    @Test
    func sessionWithUnownedCollectibleFallsBackToStarter() {
        var profile = PlayerProfile()
        let session = FocusSession(startedAt: date, plannedDuration: 1_800, collectible: CollectibleID(planet: .saturn))

        let outcome = profile.completeSession(session, at: date, rewardPolicy: QuadraticRewardPolicy())

        #expect(outcome.collectible == .starter)
        #expect(outcome.asteroidsEarned == 25)
    }

    @Test
    func usesAreClampedToStartingRange() {
        var profile = PlayerProfile()
        let moon = CollectibleID(planet: .moon)
        profile.unlock(moon, at: date)

        profile.setUsesRemaining(0, for: moon)
        #expect(profile.owned(moon)?.usesRemaining == 1)
        profile.setUsesRemaining(99, for: moon)
        #expect(profile.owned(moon)?.usesRemaining == 20)
        let changed = profile.setUsesRemaining(3, for: CollectibleID(planet: .titan))
        #expect(!changed)
    }

    @Test
    @MainActor
    func engineConsumesUsesOnlyForCompletedSessions() throws {
        let frostIo = CollectibleID(planet: .io, variant: .frost)
        var profile = PlayerProfile()
        profile.unlock(frostIo, at: date)
        profile.setFocus(frostIo)
        let stores = TestStores(profile: profile)
        let clock = MutableDateProvider(date)
        let engine = stores.makeFocusEngine(clock: clock)

        #expect(engine.projectedAsteroids(forDuration: 3_600) == 143)
        try engine.start(duration: 600)
        try engine.abandon()
        engine.acknowledgeResult()
        #expect(engine.profile.owned(frostIo)?.usesRemaining == 15)

        try engine.start(duration: 3_600)
        clock.advance(by: 3_600)
        let outcome = try engine.tick()

        #expect(outcome?.asteroidsEarned == 143)
        #expect(outcome?.multiplier == 1.4375)
        #expect(engine.profile.owned(frostIo)?.usesRemaining == 14)
        #expect(stores.history.records.map(\.collectible) == [frostIo])
    }

    @Test
    @MainActor
    func engineRevokesUsedUpFocusCollectible() throws {
        let goldenMars = CollectibleID(planet: .mars, variant: .golden)
        var profile = PlayerProfile()
        profile.unlock(goldenMars, at: date)
        profile.setFocus(goldenMars)
        profile.setUsesRemaining(1, for: goldenMars)
        let stores = TestStores(profile: profile)
        let clock = MutableDateProvider(date)
        let engine = stores.makeFocusEngine(clock: clock)

        try engine.start(duration: 1_800)
        clock.advance(by: 1_800)
        let outcome = try engine.tick()

        #expect(outcome?.collectibleRevoked == true)
        #expect(stores.profileRepository.load().focus == .starter)
        #expect(!stores.profileRepository.load().owns(goldenMars))
        #expect(stores.history.records.first?.multiplier == 2.25)
    }

    @Test
    @MainActor
    func storePersistsNotifiesAndGuardsFocus() throws {
        let stores = TestStores()
        var notified: [PlayerProfile] = []
        stores.player.onChange = { notified.append($0) }
        let saturn = CollectibleID(planet: .saturn)

        #expect(throws: PlayerStoreError.notOwned) {
            try stores.player.setFocus(saturn)
        }
        try stores.player.update { $0.unlock(saturn, at: Date(timeIntervalSince1970: 10)) }
        try stores.player.setFocus(saturn)

        #expect(stores.player.profile.focus == saturn)
        #expect(stores.profileRepository.load() == stores.player.profile)
        #expect(notified.count == 2)
        #expect(notified.last == stores.player.profile)
    }
}
