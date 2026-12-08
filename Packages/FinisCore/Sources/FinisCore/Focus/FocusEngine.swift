import Foundation

@MainActor
public final class FocusEngine {
    public private(set) var phase: FocusTimer.Phase
    public var profile: PlayerProfile { playerStore.profile }
    public var now: Date { dateProvider.now() }

    private var timer: FocusTimer
    private let playerStore: PlayerStore
    private let historyStore: SessionHistoryStore
    private let rewardPolicy: any RewardPolicy
    private let dateProvider: any DateProvider

    public init(
        playerStore: PlayerStore,
        historyStore: SessionHistoryStore,
        rewardPolicy: any RewardPolicy,
        durationPolicy: SessionDurationPolicy,
        dateProvider: any DateProvider
    ) {
        self.playerStore = playerStore
        self.historyStore = historyStore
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

    /// The reward for a session of `duration` with the current focus collectible.
    public func projectedAsteroids(forDuration duration: TimeInterval) -> Int {
        rewardPolicy.asteroids(forFocusedDuration: duration, multiplier: profile.focus.multiplier)
    }

    public func start(duration: TimeInterval, enforcesPolicy: Bool = true) throws {
        var nextTimer = timer
        try nextTimer.start(duration: duration, at: dateProvider.now(), collectible: profile.focus, enforcesPolicy: enforcesPolicy)
        if case let .running(session) = nextTimer.phase {
            try playerStore.update { $0.activeSession = session }
        }
        commit(nextTimer)
    }

    /// Completes the session once its time is up. The history record is saved before the
    /// profile; if the profile save fails the session stays active and the retry's record
    /// is deduplicated by session id, so neither store loses or doubles a session.
    @discardableResult
    public func tick() throws -> SessionOutcome? {
        var nextTimer = timer
        let date = dateProvider.now()
        let outcome = try nextTimer.tick(at: date) { session in
            try playerStore.update { profile in
                let outcome = profile.completeSession(session, at: date, rewardPolicy: rewardPolicy)
                try historyStore.append(SessionRecord(outcome))
                return outcome
            }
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
