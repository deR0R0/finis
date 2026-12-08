import Foundation
import FinisCore
import Observation

@MainActor
@Observable
final class FocusViewModel {
    private(set) var phase: FocusTimer.Phase
    private(set) var currentTime: Date
    private var selectedDurationState: TimeInterval
    private(set) var errorMessage: String?
    /// The give-up confirmation is showing on the Focus page; Deep Focus overlays request it too.
    var isConfirmingGiveUp = false

    private let engine: FocusEngine
    private let settingsStore: SettingsStore
    private let durationPolicy: SessionDurationPolicy
    private var tickerTask: Task<Void, Never>?
    /// Keeps App Nap from stretching the ticker while Finis is in the background, so the
    /// session ends (and Deep Focus releases) on time.
    private var tickerActivity: NSObjectProtocol?

    var selectedDuration: TimeInterval {
        if case .idle = phase {
            return settingsStore.settings.defaultSessionDuration
        }
        return selectedDurationState
    }

    var runningSession: FocusSession? {
        if case let .running(session) = phase { session } else { nil }
    }

    var remaining: TimeInterval {
        if case let .running(session) = phase {
            return session.remaining(at: currentTime)
        }
        return selectedDuration
    }

    var progress: Double {
        guard case let .running(session) = phase else { return 0 }
        return session.progress(at: currentTime)
    }

    var projectedAsteroids: Int {
        engine.projectedAsteroids(forDuration: selectedDuration)
    }

    /// A session is in progress or awaiting acknowledgement; the app hides navigation.
    var isImmersive: Bool {
        if case .idle = phase { return false }
        return true
    }

    /// Position of the selected duration on the dial. Square-root scaling gives the
    /// common short sessions more travel than a linear mapping would.
    var durationFraction: Double {
        let span = durationPolicy.maximum - durationPolicy.minimum
        guard span > 0 else { return 1 }
        return ((selectedDuration - durationPolicy.minimum) / span).squareRoot()
    }

    var dialFill: Double {
        switch phase {
        case .idle: durationFraction
        case .running: 1 - progress
        case .completed: 1
        case .abandoned: 0
        }
    }

    init(
        engine: FocusEngine,
        settingsStore: SettingsStore,
        durationPolicy: SessionDurationPolicy
    ) {
        self.engine = engine
        self.settingsStore = settingsStore
        self.durationPolicy = durationPolicy
        selectedDurationState = durationPolicy.clamp(settingsStore.settings.defaultSessionDuration)
        phase = engine.phase
        currentTime = engine.now
        if case .running = phase {
            startTicker()
        }
    }

    func setDurationFraction(_ fraction: Double) {
        let clamped = min(1, max(0, fraction))
        let span = durationPolicy.maximum - durationPolicy.minimum
        setSelectedDuration(durationPolicy.minimum + clamped * clamped * span)
    }

    func adjustDuration(bySteps steps: Int) {
        setSelectedDuration(selectedDuration + Double(steps) * durationPolicy.step)
    }

    func setSelectedDuration(_ duration: TimeInterval) {
        let clamped = durationPolicy.clamp(duration)
        guard clamped != selectedDuration else { return }
        selectedDurationState = clamped
        settingsStore.setDefaultDuration(selectedDurationState)
        errorMessage = settingsStore.errorMessage
    }

    func start() {
        start(duration: selectedDuration, enforcesPolicy: true)
    }

    #if DEBUG
    /// Starts a session of any length, bypassing the duration policy.
    func startTestSession(duration: TimeInterval) {
        start(duration: duration, enforcesPolicy: false)
    }
    #endif

    private func start(duration: TimeInterval, enforcesPolicy: Bool) {
        do {
            try engine.start(duration: duration, enforcesPolicy: enforcesPolicy)
            synchronizeFromEngine()
            startTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func giveUp() {
        isConfirmingGiveUp = false
        do {
            try engine.abandon()
            synchronizeFromEngine()
            stopTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func dismissResult() {
        engine.acknowledgeResult()
        synchronizeFromEngine()
        selectedDurationState = durationPolicy.clamp(settingsStore.settings.defaultSessionDuration)
    }

    func dismissError() {
        errorMessage = nil
    }

    private func startTicker() {
        stopTicker()
        tickerActivity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Focus session")
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                } catch {
                    break
                }
                guard let self else { break }
                self.refresh()
            }
        }
    }

    private func stopTicker() {
        tickerTask?.cancel()
        tickerTask = nil
        if let tickerActivity {
            ProcessInfo.processInfo.endActivity(tickerActivity)
            self.tickerActivity = nil
        }
    }

    private func refresh() {
        currentTime = engine.now
        do {
            _ = try engine.tick()
            synchronizeFromEngine()
            if case .running = phase {
                return
            }
            stopTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func synchronizeFromEngine() {
        phase = engine.phase
        currentTime = engine.now
    }
}
