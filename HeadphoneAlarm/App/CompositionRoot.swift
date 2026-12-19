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
        /// Debug builds: play through the real audio pipeline at launch and log each step.
        static let selfTestAudio = "-selftest-audio"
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
    let diagnostics: DiagnosticsModel
    let initialScreen: InitialScreen?
    private let watcher: DueAlarmWatcher
    private let scheduler: AlarmScheduling
    private let notifier: RingNotifying
    private let onUIReady: @MainActor () -> Void
    private let selfTest: (player: TonePlaying, volume: SystemVolumeControlling)?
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
        var notifier: RingNotifying
        var deviceVolume: DeviceVolumeReading
        var systemVolume: SystemVolumeControlling
        /// Called once the UI exists (the volume workaround needs a window).
        var onUIReady: @MainActor () -> Void = {}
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
        notifier = adapters.notifier
        onUIReady = adapters.onUIReady
        #if DEBUG
        selfTest = ProcessInfo.processInfo.arguments.contains(LaunchArgument.selfTestAudio)
            ? (adapters.player, adapters.systemVolume) : nil
        #else
        selfTest = nil
        #endif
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
            tonePlayer: adapters.player, vibrator: adapters.vibrator, deviceVolume: adapters.deviceVolume,
            systemVolume: adapters.systemVolume, notifier: adapters.notifier, sleeper: sleeper, now: now
        )
        previewer = TonePreviewer(routes: routes, settings: settings, player: adapters.player, deviceVolume: adapters.deviceVolume)
        navigation = NavigationModel(storage: adapters.keyValues)
        list = AlarmListModel(store: alarms, timers: timers, summary: RepeatSummary(calendar: calendar), timeFormatter: AlarmTimeFormatter())
        stopwatch = StopwatchModel(storage: adapters.keyValues, now: now)
        timersModel = TimersModel(store: timers, previewer: previewer)
        settingsModel = SettingsModel(store: settings, routes: routes, previewer: previewer)
        diagnostics = DiagnosticsModel(
            routes: routes, settings: settings, alarms: alarms, timers: timers,
            ring: ring, scheduler: adapters.scheduler, now: now
        )
        ring.onDecision = { event, route, effects in
            Log.event(.ring, "\(String(describing: event)) | route: \(Log.describe(route)) → \(String(describing: effects))")
        }
        let ring = ring
        watcher = DueAlarmWatcher(sources: [alarms, timers], sleeper: sleeper, now: now) { id, date in
            ring.alarmDue(id, occurrence: date)
        }
    }

    func start() async {
        Log.event(.ring, "start | route: \(Log.describe(self.routes.route)) | AlarmKit: \(String(describing: self.scheduler.authorization))")
        onUIReady()
        ring.start()
        observeIntents()
        // Never block start-up on a permission prompt (alarms must be reconciled regardless).
        Task { [notifier] in await notifier.requestAuthorization() }
        timers.reconcile(systemIDs: Set(scheduler.systemAlarms().keys))
        await alarms.reconcileWithSystem(ignoring: timers.ids)
        watcher.start()
        await runAudioSelfTest()
        openInitialRinging()
    }

    private func runAudioSelfTest() async {
        guard let selfTest, let output = routes.route.outputs.first else { return }
        Log.event(.app, "selftest: route \(Log.describe(routes.route))")
        for gain in [4.0, 0.5] {
            Log.event(.app, "selftest: play gain \(gain)")
            selfTest.player.play(.beacon, on: output, loop: true, duration: nil, volume: gain)
            try? await Task.sleep(for: .seconds(2))
            selfTest.player.stop()
        }
        Log.event(.app, "selftest: system volume workaround → \(selfTest.volume.setSystemVolume(0.8))")
        try? await Task.sleep(for: .seconds(1))
        Log.event(.app, "selftest: done")
    }

    /// The app came to the foreground: iOS may have changed the route without telling us.
    func becameActive() {
        routes.refresh()
        diagnostics.refresh()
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
                self?.ring.intentPerformed(id, stop: action == .stop)
            }
        }
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        arguments.firstIndex(of: flag).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
    }

    private static func liveAdapters() -> Adapters {
        let session = AudioSessionController()
        let volumeWorkaround = SystemVolumeWorkaround()
        return Adapters(
            alarmRepository: JSONFileAlarmRepository(),
            settingsRepository: UserDefaultsSettingsRepository(),
            keyValues: UserDefaultsKeyValueStore(),
            scheduler: AlarmKitScheduler(),
            route: AVAudioRouteProvider(),
            player: HeadphoneTonePlayer(session: session),
            vibrator: SystemVibrator(),
            keepAlive: SilentKeepAlive(session: session),
            notifier: RingNotifier(),
            deviceVolume: SessionOutputVolume(),
            systemVolume: volumeWorkaround,
            onUIReady: { volumeWorkaround.install() }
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
            keepAlive: silent,
            notifier: silent,
            deviceVolume: silent,
            systemVolume: silent
        )
    }
}
