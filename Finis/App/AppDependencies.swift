import FinisCore

@MainActor
final class AppDependencies {
    let navigation: AppNavigation
    let playerModel: PlayerModel
    let historyModel: HistoryModel
    let focusViewModel: FocusViewModel
    let shopViewModel: ShopViewModel
    let settingsStore: SettingsStore
    let appGuard: AppGuard
    #if DEBUG
    let debugTools: DebugTools
    #endif

    init() {
        let store = UserDefaultsKeyValueStore()
        let playerStore = PlayerStore(repository: CodableRepository(
            store: store,
            key: "finis.profile.v1",
            defaultValue: PlayerProfile()
        ))
        let historyStore = SessionHistoryStore(repository: CodableRepository(
            store: store,
            key: SessionHistoryStore.key,
            defaultValue: []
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
        let rewardPolicy = QuadraticRewardPolicy()
        let focusEngine = FocusEngine(
            playerStore: playerStore,
            historyStore: historyStore,
            rewardPolicy: rewardPolicy,
            durationPolicy: durationPolicy,
            dateProvider: dateProvider
        )
        let settingsStore = SettingsStore(
            repository: settingsRepository,
            durationPolicy: durationPolicy
        )
        self.settingsStore = settingsStore
        playerModel = PlayerModel(store: playerStore)
        historyModel = HistoryModel(store: historyStore)
        focusViewModel = FocusViewModel(
            engine: focusEngine,
            settingsStore: settingsStore,
            durationPolicy: durationPolicy
        )
        navigation = AppNavigation(focusViewModel: focusViewModel)
        appGuard = AppGuard(focusViewModel: focusViewModel, settingsStore: settingsStore)
        shopViewModel = ShopViewModel(engine: ChestEngine(playerStore: playerStore, dateProvider: dateProvider))
        #if DEBUG
        debugTools = DebugTools(
            playerStore: playerStore,
            historyStore: historyStore,
            focusViewModel: focusViewModel,
            rewardPolicy: rewardPolicy
        )
        debugTools.handleLaunchArguments()
        #endif
    }
}
