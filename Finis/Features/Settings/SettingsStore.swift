import Foundation
import FinisCore
import Observation

@MainActor
@Observable
final class SettingsStore {
    private(set) var settings: AppSettings
    private(set) var errorMessage: String?

    private let repository: CodableRepository<AppSettings>
    private let durationPolicy: SessionDurationPolicy

    var durationRange: ClosedRange<TimeInterval> {
        durationPolicy.minimum...durationPolicy.maximum
    }

    var durationStep: TimeInterval {
        durationPolicy.step
    }

    init(repository: CodableRepository<AppSettings>, durationPolicy: SessionDurationPolicy) {
        self.repository = repository
        self.durationPolicy = durationPolicy
        settings = repository.load()
        settings.defaultSessionDuration = durationPolicy.clamp(settings.defaultSessionDuration)
    }

    func setTwinklingStars(_ isEnabled: Bool) {
        settings.twinklingStars = isEnabled
        save()
    }

    func setDefaultDuration(_ duration: TimeInterval) {
        settings.defaultSessionDuration = durationPolicy.clamp(duration)
        save()
    }

    func updateDeepFocus(_ change: (inout DeepFocusSettings) -> Void) {
        change(&settings.deepFocus)
        save()
    }

    func dismissError() {
        errorMessage = nil
    }

    private func save() {
        do {
            try repository.save(settings)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
