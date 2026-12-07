import Foundation
import FinisCore
import Testing

@Suite
struct ChestTests {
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
    func openingChestDeductsCostAndUnlocksCollectible() throws {
        let (store, engine) = makeChestEngine(asteroids: 600)

        let collectible = try engine.open(.expeditionCache)

        #expect(collectible != .starter)
        #expect(store.profile.asteroids == 75)
        #expect(store.profile.collectibles.map(\.id) == [.starter, collectible])
        #expect(store.profile.collectibles.last?.unlockedAt == Date(timeIntervalSince1970: 1_000))
        #expect(store.profile.owned(collectible)?.usesRemaining == collectible.startingUses)
        #expect(store.profile.hasDiscovered(collectible.planet))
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
    func chestsNeverDuplicateUntilEveryVariantIsOwned() throws {
        let (store, engine) = makeChestEngine(asteroids: 10_000_000)
        var opened: [CollectibleID] = []

        for index in 0..<(CollectibleID.all.count - 1) {
            let before = store.profile
            let collectible = try engine.open(ChestTier.allCases[index % ChestTier.allCases.count])
            #expect(!before.owns(collectible))
            opened.append(collectible)
        }

        #expect(Set(opened).count == opened.count)
        #expect(store.profile.isCollectionComplete)
        #expect(store.profile.collectibles.count == 150)
        #expect(store.profile.discoveredPlanets.count == 25)
        let before = store.profile
        #expect(throws: ChestError.collectionComplete) {
            try engine.open(.supplyPod)
        }
        #expect(store.profile == before)
    }

    @Test
    @MainActor
    func exhaustedRaritiesAreSkipped() throws {
        var profile = PlayerProfile(asteroids: 1_000_000)
        for id in CollectibleID.all where id.rarity != .rare {
            profile.unlock(id, at: Date(timeIntervalSince1970: 0))
        }
        let (store, engine) = makeChestEngine(profile: profile)

        for _ in profile.unownedCollectibles {
            let collectible = try engine.open(.supplyPod)
            #expect(collectible.rarity == .rare)
        }
        #expect(store.profile.isCollectionComplete)
    }

    @Test
    @MainActor
    func zeroWeightRaritiesAreUsedOnlyAsFallback() throws {
        var profile = PlayerProfile(asteroids: 100_000)
        for id in CollectibleID.all where id.rarity != .legendary {
            profile.unlock(id, at: Date(timeIntervalSince1970: 0))
        }
        let (_, engine) = makeChestEngine(profile: profile)

        #expect(try engine.open(.supplyPod).rarity == .legendary)
    }

    @Test
    func drawPicksOnlyAmongRemainingVariantsOfAPlanet() {
        var generator = SeededGenerator(seed: 3)
        let candidates = [CollectibleID(planet: .mars, variant: .frost), CollectibleID(planet: .mars, variant: .golden)]
        var counts: [PlanetVariant: Int] = [:]
        for _ in 0..<1_200 {
            if let drawn = ChestTier.deepSpaceVault.draw(from: candidates, using: &generator) {
                counts[drawn.variant, default: 0] += 1
            }
        }

        #expect(Set(counts.keys) == [.frost, .golden])
        #expect((900...1_100).contains(counts[.frost] ?? 0))
    }

    @Test
    func drawFollowsTierOdds() {
        var generator = SeededGenerator(seed: 7)
        var counts: [PlanetRarity: Int] = [:]
        for _ in 0..<4_000 {
            if let drawn = ChestTier.expeditionCache.draw(from: CollectibleID.all, using: &generator), let rarity = drawn.rarity {
                counts[rarity, default: 0] += 1
            }
        }

        #expect((1_300...1_500).contains(counts[.common] ?? 0))
        #expect((1_500...1_700).contains(counts[.rare] ?? 0))
        #expect((700...900).contains(counts[.epic] ?? 0))
        #expect((130...270).contains(counts[.legendary] ?? 0))
    }

    @Test
    func drawFollowsVariantDropWeights() {
        var generator = SeededGenerator(seed: 11)
        var counts: [PlanetVariant: Int] = [:]
        for _ in 0..<10_000 {
            if let drawn = ChestTier.supplyPod.draw(from: CollectibleID.all, using: &generator) {
                counts[drawn.variant, default: 0] += 1
            }
        }

        #expect((5_700...6_300).contains(counts[.standard] ?? 0))
        #expect((100...300).contains(counts[.golden] ?? 0))
        #expect(PlanetVariant.allCases.map(\.dropWeight).reduce(0, +) == 100)
    }
}
