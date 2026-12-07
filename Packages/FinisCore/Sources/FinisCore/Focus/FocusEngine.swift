import Foundation

@MainActor
public final class FocusEngine {
    public private(set) var phase: FocusTimer.Phase
    public var profile: PlayerProfile { playerStore.profile }
    public var now: Date { dateProvider.now() }

    private var timer: FocusTimer
    private let playerStore: PlayerStore
    private let rewardPolicy: any RewardPolicy
    private let dateProvider: any DateProvider

    public init(
        playerStore: PlayerStore,
        rewardPolicy: any RewardPolicy,
        durationPolicy: SessionDurationPolicy,
        dateProvider: any DateProvider
    ) {
        self.playerStore = playerStore
        self.rewardPolicy = rewardPolicy
        self.dateProvider = dateProvider
        timer = FocusTimer(
            restoring: playerStore.profile.activeSession,
            durationPolicy: durationPolicy
        )
        phase = timer.phase
        if playerStore.profile.activeSession != nil {
            do {
                _ = try tick()
            } catch {
                phase = timer.phase
            }
        }
    }

    public func projectedAsteroids(forDuration duration: TimeInterval) -> Int {
        rewardPolicy.asteroids(forFocusedDuration: duration)
    }

    public func start(duration: TimeInterval) throws {
        var nextTimer = timer
        try nextTimer.start(duration: duration, at: dateProvider.now())
        if case let .running(session) = nextTimer.phase {
            try playerStore.update { $0.activeSession = session }
        }
        commit(nextTimer)
    }

    @discardableResult
    public func tick() throws -> SessionOutcome? {
        var nextTimer = timer
        guard let outcome = nextTimer.tick(at: dateProvider.now(), rewardPolicy: rewardPolicy) else {
            commit(nextTimer)
            return nil
        }
        try playerStore.update { profile in
            profile.record(outcome)
            profile.activeSession = nil
        }
        commit(nextTimer)
        return outcome
    }

    public func abandon() throws {
        var nextTimer = timer
        nextTimer.abandon()
        try playerStore.update { $0.activeSession = nil }
        commit(nextTimer)
    }

    public func acknowledgeResult() {
        timer.reset()
        phase = timer.phase
    }

    private func commit(_ nextTimer: FocusTimer) {
        timer = nextTimer
        phase = nextTimer.phase
    }
}
