import Foundation
import FinisCore

@MainActor
func makeChestEngine(asteroids: Int) -> (PlayerStore, ChestEngine) {
    makeChestEngine(profile: PlayerProfile(asteroids: asteroids))
}

@MainActor
func makeChestEngine(profile: PlayerProfile) -> (PlayerStore, ChestEngine) {
    let repository = CodableRepository(store: InMemoryKeyValueStore(), key: "profile", defaultValue: profile)
    let store = PlayerStore(repository: repository)
    let engine = ChestEngine(
        playerStore: store,
        dateProvider: MutableDateProvider(Date(timeIntervalSince1970: 1_000)),
        generator: SeededGenerator(seed: 42)
    )
    return (store, engine)
}

struct SeededGenerator: RandomNumberGenerator {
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

final class MutableDateProvider: DateProvider, @unchecked Sendable {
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

/// Player and history stores over one in-memory key-value store, like the app's.
@MainActor
struct TestStores {
    let backing: InMemoryKeyValueStore
    let profileRepository: CodableRepository<PlayerProfile>
    let historyRepository: CodableRepository<[SessionRecord]>
    let player: PlayerStore
    let history: SessionHistoryStore

    init(profile: PlayerProfile = PlayerProfile(), backing: InMemoryKeyValueStore = InMemoryKeyValueStore()) {
        self.backing = backing
        profileRepository = CodableRepository(store: backing, key: "profile", defaultValue: profile)
        historyRepository = CodableRepository(store: backing, key: SessionHistoryStore.key, defaultValue: [])
        player = PlayerStore(repository: profileRepository)
        history = SessionHistoryStore(repository: historyRepository)
    }

    /// Fresh stores loading the same persisted data, as after an app relaunch.
    func reopened() -> TestStores {
        TestStores(backing: backing)
    }

    func makeFocusEngine(clock: any DateProvider) -> FocusEngine {
        FocusEngine(
            playerStore: player,
            historyStore: history,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: .debug,
            dateProvider: clock
        )
    }
}

