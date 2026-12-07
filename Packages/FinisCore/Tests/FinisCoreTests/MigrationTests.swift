import Foundation
import FinisCore
import Testing

@Suite
struct MigrationTests {
    private func decode(_ json: String) throws -> PlayerProfile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(PlayerProfile.self, from: Data(json.utf8))
    }

    @Test
    func legacyProfileBecomesStandardVariantsWithFullUses() throws {
        let profile = try decode(#"""
        {"totalFocusedSeconds":0,"schemaVersion":1,"focusPlanet":"venus","ownedPlanets":[
        {"id":"earth","unlockedAt":"2026-12-07T03:15:17Z"},
        {"id":"moon","unlockedAt":"2026-12-07T03:17:27Z"},
        {"id":"venus","unlockedAt":"2026-12-07T03:17:33Z"},
        {"id":"proxima-b","unlockedAt":"2026-12-07T03:18:00Z"},
        {"id":"55-cancri-e","unlockedAt":"2026-12-07T03:20:05Z"}],
        "asteroids":6850,"completedSessionCount":0}
        """#)

        #expect(profile.schemaVersion == 2)
        #expect(profile.asteroids == 6_850)
        #expect(profile.collectibles.map(\.id) == [
            .starter,
            CollectibleID(planet: .moon),
            CollectibleID(planet: .venus),
            CollectibleID(planet: .cancri55e)
        ])
        #expect(profile.collectibles.map(\.usesRemaining) == [nil, 20, 12, 10])
        #expect(profile.collectibles[0].unlockedAt == ISO8601DateFormatter().date(from: "2026-12-07T03:15:17Z"))
        #expect(profile.focus == CollectibleID(planet: .venus))
        #expect(profile.discoveredPlanets == [.earth, .moon, .venus, .cancri55e])
    }

    @Test
    func legacyFocusOnRemovedPlanetFallsBackToStarter() throws {
        let profile = try decode(#"{"ownedPlanets":[{"id":"proxima-b","unlockedAt":"2026-01-01T00:00:00Z"}],"focusPlanet":"proxima-b"}"#)

        #expect(profile.collectibles.map(\.id) == [.starter])
        #expect(profile.focus == .starter)
        #expect(profile.discoveredPlanets == [.earth])
    }

    @Test
    func legacyDuplicatesAndUnownedFocusAreDropped() throws {
        let profile = try decode(#"{"ownedPlanets":[{"id":"mars","unlockedAt":"2026-01-01T00:00:00Z"},{"id":"mars","unlockedAt":"2026-01-02T00:00:00Z"}],"focusPlanet":"saturn"}"#)

        #expect(profile.collectibles.map(\.id) == [.starter, CollectibleID(planet: .mars)])
        #expect(profile.focus == .starter)
    }

    @Test
    func legacyCoinsAndMissingFieldsDecodeWithDefaults() throws {
        let empty = try decode("{}")
        #expect(empty.asteroids == 0)
        #expect(empty.activeSession == nil)
        #expect(empty.collectibles.map(\.id) == [.starter])
        #expect(empty.focus == .starter)

        let coins = try decode(#"{"coins":12,"completedSessionCount":3}"#)
        #expect(coins.asteroids == 12)
        #expect(coins.completedSessionCount == 3)
        let reencoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(coins)) as? [String: Any]
        #expect(reencoded?["asteroids"] as? Int == 12)
        #expect(reencoded?["coins"] == nil)
        #expect(reencoded?["ownedPlanets"] == nil)
    }

    @Test
    func legacyActiveSessionDecodesWithoutCollectible() throws {
        let profile = try decode(#"{"activeSession":{"id":"8C1D3E52-8E36-4A1D-9C8B-0F6B2B3B8E11","startedAt":"2026-01-01T00:00:00Z","plannedDuration":1500}}"#)

        #expect(profile.activeSession?.plannedDuration == 1_500)
        #expect(profile.activeSession?.collectible == nil)
    }

    @Test
    func currentProfileRoundTripsAndKeepsDiscoveryAfterRevocation() throws {
        var profile = PlayerProfile(asteroids: 40)
        let goldenMars = CollectibleID(planet: .mars, variant: .golden)
        profile.unlock(goldenMars, at: Date(timeIntervalSince1970: 100))
        profile.unlock(CollectibleID(planet: .io, variant: .frost), at: Date(timeIntervalSince1970: 200))
        profile.setFocus(goldenMars)
        profile.setUsesRemaining(1, for: goldenMars)
        _ = profile.completeSession(
            FocusSession(startedAt: Date(timeIntervalSince1970: 300), plannedDuration: 600, collectible: goldenMars),
            at: Date(timeIntervalSince1970: 900),
            rewardPolicy: QuadraticRewardPolicy()
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let decoded = try decoder.decode(PlayerProfile.self, from: encoder.encode(profile))

        #expect(decoded == profile)
        #expect(decoded.hasDiscovered(.mars))
        #expect(!decoded.owns(goldenMars))
    }

    @Test
    func currentProfileSanitizesStoredCollectibles() throws {
        let profile = try decode(#"""
        {"collectibles":[
        {"id":{"planet":"earth","variant":"standard"},"unlockedAt":"2026-01-01T00:00:00Z","usesRemaining":3},
        {"id":{"planet":"mars","variant":"golden"},"unlockedAt":"2026-01-02T00:00:00Z","usesRemaining":99},
        {"id":{"planet":"mars","variant":"golden"},"unlockedAt":"2026-01-03T00:00:00Z","usesRemaining":4},
        {"id":{"planet":"io","variant":"plaid"},"unlockedAt":"2026-01-04T00:00:00Z","usesRemaining":4},
        {"id":{"planet":"titan","variant":"frost"},"unlockedAt":"2026-01-05T00:00:00Z","usesRemaining":0},
        {"id":{"planet":"moon","variant":"aurora"},"unlockedAt":"2026-01-06T00:00:00Z"}],
        "focus":{"planet":"titan","variant":"frost"},
        "discoveredPlanets":["titan","proxima-b"]}
        """#)

        #expect(profile.collectibles.map(\.id) == [
            .starter,
            CollectibleID(planet: .mars, variant: .golden),
            CollectibleID(planet: .moon, variant: .aurora)
        ])
        #expect(profile.collectibles.map(\.usesRemaining) == [nil, 12, 20])
        #expect(profile.focus == .starter)
        #expect(profile.discoveredPlanets == [.earth, .mars, .moon, .titan])
    }
}
