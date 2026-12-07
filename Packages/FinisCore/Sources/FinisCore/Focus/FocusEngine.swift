import Foundation

@MainActor
public final class FocusEngine {
    public private(set) var phase: FocusTimer.Phase
    public private(set) var profile: PlayerProfile
    public var now: Date { dateProvider.now() }

    private var timer: FocusTimer
    private let profileRepository: CodableRepository<PlayerProfile>
    private let rewardPolicy: any RewardPolicy
    private let durationPolicy: SessionDurationPolicy
    private let dateProvider: any DateProvider

    public init(
        profileRepository: CodableRepository<PlayerProfile>,
        rewardPolicy: any RewardPolicy,
        durationPolicy: SessionDurationPolicy,
        dateProvider: any DateProvider
    ) {
        self.profileRepository = profileRepository
        self.rewardPolicy = rewardPolicy
        self.durationPolicy = durationPolicy
        self.dateProvider = dateProvider
        profile = profileRepository.load()
        timer = FocusTimer(
            restoring: profile.activeSession,
            durationPolicy: durationPolicy
        )
        phase = timer.phase
        if profile.activeSession != nil {
            do {
                _ = try tick()
            } catch {
                phase = timer.phase
            }
        }
    }

    public func projectedCoins(forDuration duration: TimeInterval) -> Int {
        rewardPolicy.coins(forFocusedDuration: duration)
    }

    public func start(duration: TimeInterval) throws {
        var nextTimer = timer
        try nextTimer.start(duration: duration, at: dateProvider.now())
        var nextProfile = profile
        if case let .running(session) = nextTimer.phase {
            nextProfile.activeSession = session
        }
        try profileRepository.save(nextProfile)
        timer = nextTimer
        profile = nextProfile
        phase = nextTimer.phase
    }

    @discardableResult
    public func tick() throws -> SessionOutcome? {
        var nextTimer = timer
        guard let outcome = nextTimer.tick(at: dateProvider.now(), rewardPolicy: rewardPolicy) else {
            timer = nextTimer
            phase = nextTimer.phase
            return nil
        }
        var nextProfile = profile
        nextProfile.record(outcome)
        nextProfile.activeSession = nil
        try profileRepository.save(nextProfile)
        timer = nextTimer
        profile = nextProfile
        phase = nextTimer.phase
        return outcome
    }

    public func abandon() throws {
        var nextTimer = timer
        nextTimer.abandon()
        var nextProfile = profile
        nextProfile.activeSession = nil
        try profileRepository.save(nextProfile)
        timer = nextTimer
        profile = nextProfile
        phase = nextTimer.phase
    }

    public func acknowledgeResult() {
        timer.reset()
        phase = timer.phase
    }
}
