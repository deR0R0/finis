import FinisCore

@MainActor
final class AppDependencies {
    let navigation = AppNavigation()
    let focusViewModel: FocusViewModel
    let settingsStore: SettingsStore

    init() {
        let store = UserDefaultsKeyValueStore()
        let profileRepository = CodableRepository(
            store: store,
            key: "finis.profile.v1",
            defaultValue: PlayerProfile()
        )
        let settingsRepository = CodableRepository(
            store: store,
            key: "finis.settings.v1",
            defaultValue: AppSettings()
        )
        let durationPolicy: SessionDurationPolicy
        #if DEBUG
        durationPolicy = .debug
        #else
        durationPolicy = .standard
        #endif
        let engine = FocusEngine(
            profileRepository: profileRepository,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: durationPolicy,
            dateProvider: SystemDateProvider()
        )
        let settingsStore = SettingsStore(
            repository: settingsRepository,
            durationPolicy: durationPolicy
        )
        self.settingsStore = settingsStore
        focusViewModel = FocusViewModel(
            engine: engine,
            settingsStore: settingsStore,
            durationPolicy: durationPolicy
        )
    }
}
