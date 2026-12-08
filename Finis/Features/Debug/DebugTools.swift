#if DEBUG
import Foundation
import FinisCore

/// Fake data for manual testing, reachable from the Debug menu and launch arguments.
@MainActor
final class DebugTools {
    static let seedSampleMonthArgument = "FinisSeedSampleMonth"
    static let testSessionArgument = "FinisDebugTestSession"
    static let testSessionDuration: TimeInterval = 120

    private let playerStore: PlayerStore
    private let focusViewModel: FocusViewModel
    private let historyStore: SessionHistoryStore
    private let rewardPolicy: any RewardPolicy
    private let calendar: Calendar

    init(
        playerStore: PlayerStore,
        historyStore: SessionHistoryStore,
        focusViewModel: FocusViewModel,
        rewardPolicy: any RewardPolicy,
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.playerStore = playerStore
        self.focusViewModel = focusViewModel
        self.historyStore = historyStore
        self.rewardPolicy = rewardPolicy
        self.calendar = calendar
    }

    /// Handles `-FinisSeedSampleMonth YES` and `-FinisDebugTestSession <seconds>`.
    func handleLaunchArguments(_ defaults: UserDefaults = .standard) {
        if defaults.bool(forKey: Self.seedSampleMonthArgument) {
            seedSampleMonth()
        }
        let testSeconds = defaults.double(forKey: Self.testSessionArgument)
        if testSeconds > 0, focusViewModel.runningSession == nil {
            startTestSession(duration: testSeconds)
        }
    }

    /// Starts a real session shorter than the duration policy allows, for Deep Focus checks.
    func startTestSession(duration: TimeInterval = testSessionDuration) {
        guard focusViewModel.runningSession == nil else { return }
        if focusViewModel.isImmersive { focusViewModel.dismissResult() }
        focusViewModel.startTestSession(duration: duration)
    }

    private static let sampleCollectibles: [CollectibleID] = [
        .starter,
        CollectibleID(planet: .moon, variant: .aurora),
        CollectibleID(planet: .mercury, variant: .frost),
        CollectibleID(planet: .ceres),
        CollectibleID(planet: .ganymede),
        CollectibleID(planet: .io),
        CollectibleID(planet: .io, variant: .infrared),
        CollectibleID(planet: .europa, variant: .frost),
        CollectibleID(planet: .titan),
        CollectibleID(planet: .mars),
        CollectibleID(planet: .mars, variant: .golden),
        CollectibleID(planet: .saturn, variant: .aurora),
        CollectibleID(planet: .kepler186f, variant: .eclipse)
    ]

    private static let sampleMinutes = [15, 20, 25, 25, 30, 30, 45, 50, 60, 90]

    /// Grants a mix of collectibles and records sessions across this month so far and the
    /// second half of the previous month. Leaves the asteroid balance untouched.
    func seedSampleMonth() {
        let now = Date()
        guard let month = calendar.dateInterval(of: .month, for: now),
              let previous = calendar.date(byAdding: .day, value: -14, to: month.start) else { return }
        var generator = SystemRandomNumberGenerator()
        var records: [SessionRecord] = []
        var day = calendar.startOfDay(for: previous)
        while day < now {
            let count = [0, 1, 1, 2, 2, 3, 3, 4, 5].randomElement(using: &generator) ?? 0
            for _ in 0..<count {
                let minutes = Self.sampleMinutes.randomElement(using: &generator) ?? 25
                let start = day.addingTimeInterval(TimeInterval(Int.random(in: (8 * 60)...(21 * 60), using: &generator) * 60))
                let end = start.addingTimeInterval(TimeInterval(minutes * 60))
                guard end < now else { continue }
                let collectible = Self.sampleCollectibles.randomElement(using: &generator) ?? .starter
                records.append(SessionRecord(
                    startedAt: start,
                    completedAt: end,
                    duration: end.timeIntervalSince(start),
                    collectible: collectible,
                    multiplier: collectible.multiplier,
                    asteroidsEarned: rewardPolicy.asteroids(forFocusedDuration: end.timeIntervalSince(start), multiplier: collectible.multiplier)
                ))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        do {
            try historyStore.append(contentsOf: records)
            try playerStore.update { profile in
                for collectible in Self.sampleCollectibles {
                    profile.unlock(collectible, at: now)
                }
                profile.completedSessionCount += records.count
                profile.totalFocusedSeconds += records.reduce(0) { $0 + $1.duration }
            }
        } catch {
            assertionFailure("Seeding failed: \(error)")
        }
    }

    func addAsteroids(_ amount: Int = 10_000) {
        try? playerStore.update { $0.asteroids += amount }
    }

    /// Leaves the focus collectible one use from being revoked.
    func useUpFocusPlanet() {
        try? playerStore.update { profile in
            let focus = profile.focus
            profile.setUsesRemaining(1, for: focus)
        }
    }

    func resetProgress() {
        try? historyStore.removeAll()
        try? playerStore.update { $0 = PlayerProfile() }
    }
}
#endif
