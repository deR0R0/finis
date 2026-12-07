import FinisCore

@MainActor
final class AppDependencies {
    let navigation: AppNavigation
    let playerModel: PlayerModel
    let focusViewModel: FocusViewModel
    let shopViewModel: ShopViewModel
    let settingsStore: SettingsStore

    init() {
        let store = UserDefaultsKeyValueStore()
        let playerStore = PlayerStore(repository: CodableRepository(
            store: store,
            key: "finis.profile.v1",
            defaultValue: PlayerProfile()
        ))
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
        let dateProvider = SystemDateProvider()
        let focusEngine = FocusEngine(
            playerStore: playerStore,
            rewardPolicy: QuadraticRewardPolicy(),
            durationPolicy: durationPolicy,
            dateProvider: dateProvider
        )
        let settingsStore = SettingsStore(
            repository: settingsRepository,
            durationPolicy: durationPolicy
        )
        self.settingsStore = settingsStore
        playerModel = PlayerModel(store: playerStore)
        focusViewModel = FocusViewModel(
            engine: focusEngine,
            settingsStore: settingsStore,
            durationPolicy: durationPolicy
        )
        navigation = AppNavigation(focusViewModel: focusViewModel)
        shopViewModel = ShopViewModel(engine: ChestEngine(playerStore: playerStore, dateProvider: dateProvider))
    }
}
