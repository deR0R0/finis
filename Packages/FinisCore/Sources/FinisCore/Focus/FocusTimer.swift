import Foundation

public enum FocusTimerError: Error, Equatable, Sendable {
    case alreadyRunning
    case invalidDuration
}

public struct FocusTimer: Sendable {
    public enum Phase: Equatable, Sendable {
        case idle
        case running(FocusSession)
        case completed(SessionOutcome)
        case abandoned(FocusSession)
    }

    public private(set) var phase: Phase
    private let durationPolicy: SessionDurationPolicy

    public init(
        restoring session: FocusSession? = nil,
        durationPolicy: SessionDurationPolicy = .standard
    ) {
        self.phase = session.map(Phase.running) ?? .idle
        self.durationPolicy = durationPolicy
    }

    /// - Parameter enforcesPolicy: Pass `false` (debug tooling only) to accept any positive duration.
    public mutating func start(
        duration: TimeInterval,
        at date: Date,
        collectible: CollectibleID? = nil,
        enforcesPolicy: Bool = true
    ) throws(FocusTimerError) {
        if case .running = phase {
            throw .alreadyRunning
        }
        guard enforcesPolicy ? durationPolicy.contains(duration) : duration.isFinite && duration > 0 else {
            throw .invalidDuration
        }
        phase = .running(FocusSession(startedAt: date, plannedDuration: duration, collectible: collectible))
    }

    /// Completes the running session once its time is up, using `complete` to settle the
    /// outcome. If `complete` throws, the timer keeps running.
    @discardableResult
    public mutating func tick(
        at date: Date,
        complete: (FocusSession) throws -> SessionOutcome
    ) rethrows -> SessionOutcome? {
        guard case let .running(session) = phase, session.isComplete(at: date) else {
            return nil
        }
        let outcome = try complete(session)
        phase = .completed(outcome)
        return outcome
    }

    public mutating func abandon() {
        guard case let .running(session) = phase else { return }
        phase = .abandoned(session)
    }

    public mutating func reset() {
        switch phase {
        case .completed, .abandoned:
            phase = .idle
        case .idle, .running:
            break
        }
    }
}
