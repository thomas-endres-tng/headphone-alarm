import AlarmCore
import Foundation

/// The only place that instantiates adapters and wires the core (AGENTS.md §1).
@MainActor
final class CompositionRoot {
    enum LaunchArgument {
        static let uiTesting = "-ui-testing"
        static let demoData = "-demo-data"
        static let noHeadphones = "-no-headphones"
        /// Ticks "iPhone Speaker" in the device selection.
        static let tickSpeaker = "-tick-speaker"
        /// `-screen editor|settings|ringing|timer-ringing` opens a screen directly (manual screenshots).
        static let screen = "-screen"
        /// `-tab alarms|stopwatch|timers` selects the start tab.
        static let tab = "-tab"
    }

    enum InitialScreen: String {
        case editor, settings, ringing
        case timerRinging = "timer-ringing"
    }

    let calendar: Calendar = .autoupdatingCurrent
    let alarms: AlarmStore
    let timers: TimerStore
    let settings: SettingsStore
    let routes: RouteMonitor
    let ring: RingController
    let previewer: TonePreviewer
    let navigation: NavigationModel
    let list: AlarmListModel
    let stopwatch: StopwatchModel
    let timersModel: TimersModel
    let settingsModel: SettingsModel
    let initialScreen: InitialScreen?
    private let watcher: DueAlarmWatcher
    private let scheduler: AlarmScheduling
    private var intentObserver: NSObjectProtocol?

    private struct Adapters {
        var alarmRepository: AlarmRepository
        var settingsRepository: SettingsRepository
        var keyValues: KeyValueStoring
        var scheduler: AlarmScheduling & TimerScheduling
        var route: AudioRouteProviding
        var player: TonePlaying
        var vibrator: Vibrating
        var keepAlive: KeepAliveControlling
    }

    static func make(arguments: [String]) -> CompositionRoot {
        guard arguments.contains(LaunchArgument.uiTesting) else {
            return CompositionRoot(adapters: liveAdapters(), initialScreen: nil)
        }
        let adapters = testAdapters(arguments)
        if let tab = value(after: LaunchArgument.tab, in: arguments).flatMap(AppTab.init) {
            adapters.keyValues.setValue(tab, forKey: NavigationModel.storageKey)
        }
        let screen = value(after: LaunchArgument.screen, in: arguments).flatMap(InitialScreen.init)
        return CompositionRoot(adapters: adapters, initialScreen: screen)
    }

    private init(adapters: Adapters, initialScreen: InitialScreen?) {
        self.initialScreen = initialScreen
        scheduler = adapters.scheduler
        let now: @Sendable () -> Date = { Date() }
        let sleeper: Sleeper = { try await Task.sleep(for: $0) }
        let keepAlive = KeepAliveCoordinator(keepAlive: adapters.keepAlive)
        alarms = AlarmStore(
            repository: adapters.alarmRepository, scheduler: adapters.scheduler,
            keepAlive: keepAlive, calendar: calendar, now: now
        )
        timers = TimerStore(storage: adapters.keyValues, scheduler: adapters.scheduler, keepAlive: keepAlive, now: now)
        settings = SettingsStore(repository: adapters.settingsRepository)
        routes = RouteMonitor(provider: adapters.route)
        ring = RingController(
            sources: [alarms, timers], settings: settings, routes: routes, scheduler: adapters.scheduler,
            tonePlayer: adapters.player, vibrator: adapters.vibrator, sleeper: sleeper, now: now
        )
        previewer = TonePreviewer(routes: routes, settings: settings, player: adapters.player)
        navigation = NavigationModel(storage: adapters.keyValues)
        list = AlarmListModel(store: alarms, summary: RepeatSummary(calendar: calendar), timeFormatter: AlarmTimeFormatter())
        stopwatch = StopwatchModel(storage: adapters.keyValues, now: now)
        timersModel = TimersModel(store: timers, previewer: previewer)
        settingsModel = SettingsModel(store: settings, routes: routes, previewer: previewer)
        let ring = ring
        watcher = DueAlarmWatcher(sources: [alarms, timers], sleeper: sleeper, now: now) { id, date in
            ring.alarmDue(id, occurrence: date)
        }
    }

    func start() async {
        ring.start()
        settings.remember(routes.route, at: Date())
        observeIntents()
        timers.reconcile(systemIDs: Set(scheduler.systemAlarms().keys))
        await alarms.reconcileWithSystem(ignoring: timers.ids)
        watcher.start()
        openInitialRinging()
    }

    func makeEditor(for alarm: Alarm?) -> AlarmEditorModel {
        AlarmEditorModel(
            alarm: alarm,
            defaultTime: AlarmTime(date: Date(), calendar: calendar),
            store: alarms,
            summary: RepeatSummary(calendar: calendar),
            calendar: calendar,
            previewer: previewer
        )
    }

    private func openInitialRinging() {
        switch initialScreen {
        case .ringing: alarms.sortedAlarms.first.map { ring.alarmDue($0.id) }
        case .timerRinging: timers.sortedTimers(at: Date()).first.map { ring.alarmDue($0.id) }
        case .editor, .settings, nil: break
        }
    }

    private func observeIntents() {
        intentObserver = NotificationCenter.default.addObserver(
            forName: .alarmIntentPerformed, object: nil, queue: .main
        ) { [weak self] note in
            guard let id = note.userInfo?["id"] as? UUID,
                  let action = (note.userInfo?["action"] as? String).flatMap(AlarmIntentAction.init) else { return }
            MainActor.assumeIsolated {
                self?.ring.handle(action == .stop ? .systemStopped(id) : .systemSnoozed(id))
            }
        }
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        arguments.firstIndex(of: flag).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
    }

    private static func liveAdapters() -> Adapters {
        let session = AudioSessionController()
        return Adapters(
            alarmRepository: JSONFileAlarmRepository(),
            settingsRepository: UserDefaultsSettingsRepository(),
            keyValues: UserDefaultsKeyValueStore(),
            scheduler: AlarmKitScheduler(),
            route: AVAudioRouteProvider(),
            player: HeadphoneTonePlayer(session: session),
            vibrator: SystemVibrator(),
            keepAlive: SilentKeepAlive(session: session)
        )
    }

    private static func testAdapters(_ arguments: [String]) -> Adapters {
        let demo = arguments.contains(LaunchArgument.demoData)
        let silent = UITestingAdapters.Silent()
        let keyValues = UITestingAdapters.KeyValues()
        if demo { UITestingAdapters.seedDemoState(keyValues, now: Date()) }
        let route = arguments.contains(LaunchArgument.noHeadphones)
            ? AudioRoute.speaker
            : AudioRoute(outputs: [UITestingAdapters.airPods])
        var settings = demo ? UITestingAdapters.demoSettings() : AlarmSettings()
        if arguments.contains(LaunchArgument.tickSpeaker) { settings.toggle(.iPhoneSpeaker) }
        return Adapters(
            alarmRepository: UITestingAdapters.AlarmStorage(demo ? UITestingAdapters.demoAlarms() : []),
            settingsRepository: UITestingAdapters.SettingsStorage(settings),
            keyValues: keyValues,
            scheduler: UITestingAdapters.Scheduler(),
            route: UITestingAdapters.Route(route),
            player: silent,
            vibrator: silent,
            keepAlive: silent
        )
    }
}
