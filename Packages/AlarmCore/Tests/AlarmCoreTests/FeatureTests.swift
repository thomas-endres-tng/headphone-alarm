import Foundation
import Testing
@testable import AlarmCore

@MainActor
@Suite("Alarm management")
struct AlarmManagementTests {
    @Test("List is sorted by time of day")
    func sorting() {
        let world = World(alarms: [
            Alarm(time: AlarmTime(hour: 7, minute: 30)),
            Alarm(time: AlarmTime(hour: 6, minute: 0)),
            Alarm(time: AlarmTime(hour: 22, minute: 15)),
        ])
        let model = AlarmListModel(
            store: world.alarms, summary: RepeatSummary(calendar: world.calendar),
            timeFormatter: AlarmTimeFormatter(locale: Locale(identifier: "de_DE"))
        )
        #expect(model.rows.map(\.time) == ["06:00", "07:30", "22:15"])
    }

    @Test("Save new alarm: enabled and scheduled, keep-alive on")
    func saveNew() async {
        let world = World()
        let editor = AlarmEditorModel(
            alarm: nil, defaultTime: AlarmTime(hour: 6, minute: 45), store: world.alarms,
            summary: RepeatSummary(calendar: world.calendar), calendar: world.calendar, previewer: world.previewer
        )
        #expect(editor.title == "Add Alarm")
        await editor.save()
        let alarm = try! #require(world.alarms.alarms.first)
        #expect(alarm.time == AlarmTime(hour: 6, minute: 45))
        #expect(alarm.isEnabled)
        #expect(alarm.label == "Alarm")
        #expect(alarm.snooze.minutes == 9)
        #expect(world.scheduler.system[alarm.id] == .scheduled)
        #expect(world.keepAlive.isActive)
        #expect(world.alarmRepository.stored == world.alarms.alarms)
    }

    @Test("Editing a disabled alarm enables and reschedules it")
    func editDisabled() async {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0), isEnabled: false)
        let world = World(alarms: [alarm])
        let editor = AlarmEditorModel(
            alarm: alarm, defaultTime: alarm.time, store: world.alarms,
            summary: RepeatSummary(calendar: world.calendar), calendar: world.calendar, previewer: world.previewer
        )
        editor.time = AlarmTime(hour: 7, minute: 10)
        editor.label = "   "
        await editor.save()
        let saved = world.alarms.alarm(withID: alarm.id)
        #expect(saved?.time == AlarmTime(hour: 7, minute: 10))
        #expect(saved?.isEnabled == true)
        #expect(saved?.label == "Alarm")
    }

    @Test("Toggle off cancels, last enabled releases keep-alive")
    func toggleOff() async {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0))
        let world = World(alarms: [alarm])
        await world.alarms.setEnabled(alarm.id, true)
        await world.alarms.setEnabled(alarm.id, false)
        #expect(world.scheduler.system[alarm.id] == nil)
        #expect(!world.keepAlive.isActive)
    }

    @Test("Delete removes and unschedules")
    func delete() async {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0))
        let world = World(alarms: [alarm])
        await world.alarms.setEnabled(alarm.id, true)
        world.alarms.delete(alarm.id)
        #expect(world.alarms.alarms.isEmpty)
        #expect(world.scheduler.calls.last == "cancel \(alarm.id)")
    }

    @Test("Permission is requested the first time an alarm is enabled; denial shows banner")
    func permission() async {
        let world = World()
        world.scheduler.authorization = .notDetermined
        world.scheduler.authorizationAfterRequest = .denied
        world.scheduler.scheduleError = .notAuthorized
        await world.alarms.save(Alarm(time: AlarmTime(hour: 7, minute: 0)))
        #expect(world.scheduler.calls.first == "requestAuthorization")
        #expect(world.alarms.lastError == .notAuthorized)
        let model = AlarmListModel(store: world.alarms, summary: RepeatSummary(), timeFormatter: AlarmTimeFormatter())
        #expect(model.showsPermissionBanner)
    }

    @Test("Keep-alive failure shows warning")
    func keepAliveWarning() async {
        let world = World()
        world.keepAlive.succeeds = false
        await world.alarms.save(Alarm(time: AlarmTime(hour: 7, minute: 0)))
        let model = AlarmListModel(store: world.alarms, summary: RepeatSummary(), timeFormatter: AlarmTimeFormatter())
        #expect(model.showsKeepAliveWarning)
    }

    @Test("Relaunch: reconcile disables one-time alarms that rang while the app was dead")
    func reconcile() {
        let now = TestCalendar.date(2026, 12, 18, 9, 0)
        let rang = Alarm(time: AlarmTime(hour: 7, minute: 0), scheduledFireDate: TestCalendar.date(2026, 12, 18, 7, 0))
        let pending = Alarm(time: AlarmTime(hour: 10, minute: 0), scheduledFireDate: TestCalendar.date(2026, 12, 18, 10, 0))
        let repeating = Alarm(time: AlarmTime(hour: 7, minute: 0), repeatDays: [.monday])
        let stale = UUID()
        let plan = AlarmReconciler.plan(alarms: [rang, pending, repeating], system: [pending.id, stale], now: now)
        #expect(plan.disable == [rang.id])
        #expect(plan.schedule == [repeating.id])
        #expect(plan.cancel == [stale])
    }
}

@MainActor
@Suite("Ring controller integration")
struct RingControllerTests {
    let oneShot = Alarm(time: AlarmTime(hour: 7, minute: 0), sound: .tone(.chimes))

    @Test("AlarmKit alerting with headphones plays tone on headphones")
    func playsOnHeadphones() {
        let world = World(alarms: [oneShot], route: Outputs.route(Outputs.airPods))
        world.scheduler.emit([oneShot.id: .alerting])
        #expect(world.player.isPlaying)
        #expect(world.player.played.first?.output == Outputs.airPods)
        #expect(world.player.played.first?.tone == .chimes)
    }

    @Test("Speaker safety: never plays a tone on the speaker")
    func speakerSafety() {
        let world = World(alarms: [oneShot], route: .speaker)
        world.scheduler.emit([oneShot.id: .alerting])
        #expect(world.player.played.isEmpty)
        #expect(world.vibrator.isVibrating)
    }

    @Test("Unplugging with iPhone Speaker ticked moves the alarm to the speaker")
    func unplugToSpeaker() {
        let world = World(alarms: [oneShot], settings: AlarmSettings(selection: Selections.anyPlusSpeaker), route: Outputs.route(Outputs.airPods))
        world.scheduler.emit([oneShot.id: .alerting])
        world.routeProvider.change(to: .speaker)
        #expect(world.player.isPlaying)
        #expect(world.player.played.map(\.output.kind) == [.bluetoothA2DP, .builtInSpeaker])
        #expect(!world.vibrator.isVibrating)
    }

    @Test("Unplugging headphones while ringing stops tone and vibrates")
    func unplug() {
        let world = World(alarms: [oneShot], route: Outputs.route(Outputs.airPods))
        world.scheduler.emit([oneShot.id: .alerting])
        world.routeProvider.change(to: .speaker)
        #expect(!world.player.isPlaying)
        #expect(world.vibrator.isVibrating)
        #expect(world.player.played.count == 1)
    }

    @Test("Stop from lock screen stops sound and switches one-time alarm off")
    func lockScreenStop() {
        let world = World(alarms: [oneShot], route: Outputs.route(Outputs.airPods))
        world.scheduler.emit([oneShot.id: .alerting])
        world.scheduler.emit([:])
        #expect(!world.player.isPlaying)
        #expect(world.alarms.alarm(withID: oneShot.id)?.isEnabled == false)
    }

    @Test("Repeating alarm stays on after stop")
    func repeatingStaysOn() {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0), repeatDays: Weekday.workdays)
        let world = World(alarms: [alarm], route: Outputs.route(Outputs.airPods))
        world.scheduler.emit([alarm.id: .alerting])
        world.ring.stop()
        #expect(world.alarms.alarm(withID: alarm.id)?.isEnabled == true)
        #expect(world.scheduler.calls.contains("stop \(alarm.id)"))
    }

    @Test("Do nothing: no sound, no vibration, system alert dismissed")
    func doNothing() {
        let world = World(alarms: [oneShot], settings: AlarmSettings(fallback: .doNothing))
        world.scheduler.emit([oneShot.id: .alerting])
        #expect(world.player.played.isEmpty)
        #expect(world.vibrator.startCount == 0)
        #expect(world.scheduler.calls.contains("stop \(oneShot.id)"))
    }

    @Test("Headphones removed during snooze → vibrate on re-ring")
    func snoozeThenUnplug() {
        let world = World(alarms: [oneShot], route: Outputs.route(Outputs.airPods))
        world.scheduler.emit([oneShot.id: .alerting])
        world.ring.snooze()
        world.scheduler.emit([oneShot.id: .countdown])
        world.routeProvider.change(to: .speaker)
        world.now.value = world.now.value.addingTimeInterval(9 * 60)
        world.scheduler.emit([oneShot.id: .alerting])
        #expect(world.vibrator.isVibrating)
        #expect(world.player.played.count == 1)
    }

    @Test("Route changes remember headphones")
    func remembersHeadphones() {
        let world = World()
        world.routeProvider.change(to: Outputs.route(Outputs.sony))
        #expect(world.settings.settings.knownDevices.map(\.id) == [Outputs.sony.uid])
    }

    @Test("Safety-net watcher picks the earliest enabled alarm")
    func watcher() {
        let now = TestCalendar.date(2026, 12, 18, 6, 0)
        let a = Alarm(time: AlarmTime(hour: 7, minute: 0))
        let b = Alarm(time: AlarmTime(hour: 6, minute: 30))
        let off = Alarm(time: AlarmTime(hour: 6, minute: 10), isEnabled: false)
        let world = World(alarms: [a, b, off], now: now)
        let next = DueAlarmWatcher.nextDue(world.alarms.upcomingDue(after: now))
        #expect(next?.ids == [b.id])
        #expect(next?.date == TestCalendar.date(2026, 12, 18, 6, 30))
    }
}

@MainActor
@Suite("Settings")
struct SettingsTests {
    @Test("Test sound without headphones does not play")
    func testSoundNoHeadphones() {
        let world = World(route: .speaker)
        let model = SettingsModel(store: world.settings, routes: world.routes, previewer: world.previewer)
        model.playTestSound()
        #expect(model.testSoundMessage == "No selected device connected")
        #expect(world.player.played.isEmpty)
    }

    @Test("Test sound on speaker when iPhone Speaker is ticked")
    func testSoundSpeaker() {
        let world = World(settings: AlarmSettings(selection: Selections.anyPlusSpeaker), route: .speaker)
        let model = SettingsModel(store: world.settings, routes: world.routes, previewer: world.previewer)
        #expect(model.currentAlarmOutputName == "iPhone Speaker")
        model.playTestSound()
        #expect(world.player.played.first?.output.kind == .builtInSpeaker)
    }

    @Test("Sound preview on speaker only when iPhone Speaker is ticked")
    func previewOnSpeaker() {
        let world = World(settings: AlarmSettings(selection: Selections.anyPlusSpeaker), route: .speaker)
        let editor = AlarmEditorModel(
            alarm: nil, defaultTime: AlarmTime(hour: 7, minute: 0), store: world.alarms,
            summary: RepeatSummary(), calendar: world.calendar, previewer: world.previewer
        )
        editor.select(.tone(.harp))
        #expect(world.player.played.first?.output.kind == .builtInSpeaker)
    }

    @Test("Test sound with headphones plays on them")
    func testSoundHeadphones() {
        let world = World(route: Outputs.route(Outputs.wired))
        let model = SettingsModel(store: world.settings, routes: world.routes, previewer: world.previewer)
        model.playTestSound()
        #expect(world.player.played.first?.output == Outputs.wired)
    }

    @Test("Sound preview without headphones selects but does not play")
    func previewWithoutHeadphones() {
        let world = World(route: .speaker)
        let editor = AlarmEditorModel(
            alarm: nil, defaultTime: AlarmTime(hour: 7, minute: 0), store: world.alarms,
            summary: RepeatSummary(), calendar: world.calendar, previewer: world.previewer
        )
        editor.select(.tone(.harp))
        #expect(editor.sound == .tone(.harp))
        #expect(world.player.played.isEmpty)
    }

    @Test("Rows show connected badge and selection; settings persist")
    func rows() {
        let world = World(route: Outputs.route(Outputs.airPods))
        world.routeProvider.change(to: Outputs.route(Outputs.airPods))
        world.settings.remember(Outputs.route(Outputs.sony), at: .distantPast)
        let model = SettingsModel(store: world.settings, routes: world.routes, previewer: world.previewer)
        model.toggle(Outputs.airPods.uid)
        model.setFallback(.doNothing)
        #expect(model.devices.map(\.name) == ["iPhone Speaker", "AirPods Pro", "Sony WH-1000XM5"])
        #expect(model.devices.map(\.canForget) == [false, true, true])
        #expect(model.devices[1].isConnected)
        #expect(model.devices[1].isSelected)
        #expect(!model.isAnyHeadphonesSelected)
        model.toggle(AudioOutput.builtInSpeakerID)
        #expect(model.devices[0].isSelected)
        let reloaded = SettingsStore(repository: world.settingsRepository)
        #expect(reloaded.settings.fallback == .doNothing)
        #expect(reloaded.settings.selection == DeviceSelection(anyHeadphones: false, devices: [Outputs.airPods.uid, AudioOutput.builtInSpeakerID]))
    }

    @Test("Changing settings while ringing re-evaluates the outcome")
    func settingsChangeWhileRinging() {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0))
        let world = World(alarms: [alarm], route: Outputs.route(Outputs.jbl))
        world.scheduler.emit([alarm.id: .alerting])
        #expect(world.player.isPlaying)
        world.settings.toggle(Outputs.airPods)
        #expect(!world.player.isPlaying)
        #expect(world.vibrator.isVibrating)
    }
}
