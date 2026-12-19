import Foundation
import Testing
@testable import AlarmCore

@Suite("Countdown timer")
struct CountdownTimerTests {
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    @Test("Pause and resume continue from the paused remaining time")
    func pauseResume() {
        var timer = CountdownTimer(duration: 300, label: "", sound: .tone(.beacon), state: .running(endDate: t0 + 120))
        timer.pause(at: t0)
        #expect(timer.remaining(at: t0 + 30) == 120)
        timer.resume(at: t0 + 30)
        #expect(timer.remaining(at: t0 + 30) == 120)
        #expect(timer.progress(at: t0 + 30) == 0.4)
    }

    @Test("Label defaults to the duration")
    func label() {
        #expect(CountdownTimer(duration: 300, label: "", sound: .none, state: .paused(remaining: 1)).displayLabel == "5 min")
        #expect(CountdownTimer(duration: 300, label: "Tea", sound: .none, state: .paused(remaining: 1)).displayLabel == "Tea")
    }

    @Test("Recents: newest first, merged, at most 10")
    func recents() {
        var list: [RecentTimer] = []
        for minutes in 1...12 {
            list = RecentTimer.inserting(RecentTimer(duration: TimeInterval(minutes * 60), label: "", sound: .none), into: list)
        }
        list = RecentTimer.inserting(RecentTimer(duration: 600, label: "", sound: .none), into: list)
        #expect(list.count == 10)
        #expect(list.first?.duration == 600)
        #expect(list.filter { $0.duration == 600 }.count == 1)
    }

    @Test("Zero duration cannot start")
    func zero() {
        #expect(TimerDuration().isZero)
        #expect(TimerDuration.default.interval == 900)
    }
}

@MainActor
@Suite("Timer store & model")
struct TimerStoreTests {
    @Test("Start schedules, lists, adds to recents and keeps audio alive")
    func start() async {
        let world = World()
        let model = TimersModel(store: world.timers, previewer: world.previewer)
        model.duration = TimerDuration(minutes: 5)
        await model.start()
        let timer = try! #require(world.timers.timers.first)
        #expect(world.scheduler.calls.contains("scheduleTimer \(timer.id) 300"))
        #expect(model.activeRows(at: world.now.value + 1).first?.remaining == "4:59")
        #expect(model.activeRows(at: world.now.value).first?.label == "5 min")
        #expect(model.recentRows.map(\.label) == ["5 min"])
        #expect(world.keepAlive.isActive)
    }

    @Test("Start is disabled for zero duration")
    func zero() async {
        let world = World()
        let model = TimersModel(store: world.timers, previewer: world.previewer)
        model.duration = TimerDuration()
        #expect(!model.canStart)
        await model.start()
        #expect(world.timers.timers.isEmpty)
    }

    @Test("Multiple timers are listed soonest first")
    func multiple() async {
        let world = World()
        await world.timers.start(duration: 600, label: "", sound: .none)
        await world.timers.start(duration: 180, label: "", sound: .none)
        let model = TimersModel(store: world.timers, previewer: world.previewer)
        #expect(model.activeRows(at: world.now.value).map(\.label) == ["3 min", "10 min"])
    }

    @Test("Pause, resume, cancel")
    func pauseResumeCancel() async {
        let world = World()
        await world.timers.start(duration: 120, label: "", sound: .none)
        let id = world.timers.timers[0].id
        let model = TimersModel(store: world.timers, previewer: world.previewer)
        model.togglePause(id)
        #expect(!world.keepAlive.isActive)
        world.now.value += 30
        model.togglePause(id)
        #expect(world.timers.timers[0].remaining(at: world.now.value) == 120)
        #expect(world.scheduler.calls.suffix(2) == ["pause \(id)", "resume \(id)"])
        model.cancel(id)
        #expect(world.timers.timers.isEmpty)
        #expect(world.scheduler.calls.last == "cancelTimer \(id)")
    }

    @Test("Running timer alone keeps the audio session alive; alarms off do not stop it")
    func keepAlive() async {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0))
        let world = World(alarms: [alarm])
        await world.alarms.setEnabled(alarm.id, true)
        await world.timers.start(duration: 60, label: "", sound: .none)
        await world.alarms.setEnabled(alarm.id, false)
        #expect(world.keepAlive.isActive)
        world.timers.cancel(world.timers.timers[0].id)
        #expect(!world.keepAlive.isActive)
    }

    @Test("Restart from recents")
    func recents() async {
        let world = World()
        await world.timers.start(duration: 300, label: "", sound: .none)
        world.timers.cancel(world.timers.timers[0].id)
        let model = TimersModel(store: world.timers, previewer: world.previewer)
        await model.startRecent(world.timers.recents[0].id)
        #expect(world.timers.timers.first?.duration == 300)
        model.deleteRecent(world.timers.recents[0].id)
        #expect(model.recentRows.isEmpty)
    }

    @Test("Relaunch: running timers survive, finished ones are dropped")
    func relaunch() async {
        let world = World()
        await world.timers.start(duration: 600, label: "", sound: .none)
        await world.timers.start(duration: 60, label: "", sound: .none)
        world.now.value += 180
        let relaunched = TimerStore(storage: world.keyValues, scheduler: world.scheduler, keepAlive: world.coordinator, now: { world.now.value })
        relaunched.reconcile(systemIDs: [])
        #expect(relaunched.timers.count == 1)
        #expect(relaunched.timers[0].remaining(at: world.now.value) == 420)
    }

    @Test("Alarm reconciliation leaves timers alone")
    func reconcileIgnoresTimers() async {
        let world = World()
        await world.timers.start(duration: 600, label: "", sound: .none)
        await world.alarms.reconcileWithSystem(ignoring: world.timers.ids)
        #expect(!world.scheduler.calls.contains { $0.hasPrefix("cancel ") })
    }

    @Test("Preview of When Timer Ends sound only with headphones")
    func preview() {
        let world = World(route: .speaker)
        let model = TimersModel(store: world.timers, previewer: world.previewer)
        model.select(.tone(.harp))
        #expect(model.sound == .tone(.harp))
        #expect(world.player.played.isEmpty)
    }
}

@MainActor
@Suite("Timer ringing")
struct TimerRingingTests {
    func runningTimer(_ world: World, sound: AlarmSound = .tone(.pulse)) async -> UUID {
        await world.timers.start(duration: 300, label: "Tea", sound: sound)
        return world.timers.timers[0].id
    }

    @Test("Timer end with headphones plays its sound; secondary action is Repeat")
    func headphones() async {
        let world = World(route: Outputs.route(Outputs.airPods))
        let id = await runningTimer(world)
        world.scheduler.emit([id: .alerting])
        #expect(world.player.played.first?.tone == .pulse)
        #expect(world.ring.ringingInfo?.kind == .timer)
        #expect(world.ring.ringingInfo?.label == "Tea")
        #expect(world.ring.ringingInfo?.kind.secondaryActionTitle == "Repeat")
    }

    @Test("Timer ends without headphones, vibrate only — never the speaker")
    func vibrate() async {
        let world = World(route: .speaker)
        let id = await runningTimer(world)
        world.scheduler.emit([id: .alerting])
        #expect(world.player.played.isEmpty)
        #expect(world.ring.state.ringing?.systemAlertActive == true)
    }

    @Test("Timer ends with Do Nothing: silent and removed")
    func doNothing() async {
        let world = World(settings: AlarmSettings(fallback: .doNothing), route: .speaker)
        let id = await runningTimer(world)
        world.scheduler.emit([id: .alerting])
        #expect(world.player.played.isEmpty)
        #expect(world.vibrator.startCount == 0)
        #expect(world.timers.timers.isEmpty)
    }

    @Test("Timer ends on speaker when iPhone Speaker is ticked")
    func speaker() async {
        let world = World(settings: AlarmSettings(selection: Selections.anyPlusSpeaker), route: .speaker)
        let id = await runningTimer(world)
        world.scheduler.emit([id: .alerting])
        #expect(world.player.played.first?.output.kind == .builtInSpeaker)
        #expect(world.player.played.first?.tone == .pulse)
        #expect(world.vibrator.startCount == 0)
    }

    @Test("Timer ends on ticked Bluetooth speaker")
    func bluetoothSpeaker() async {
        let world = World(settings: AlarmSettings(selection: Selections.airPodsJblSpeaker), route: Outputs.route(Outputs.jbl))
        let id = await runningTimer(world)
        world.scheduler.emit([id: .alerting])
        #expect(world.player.played.first?.output == Outputs.jbl)
    }

    @Test("Repeat after hand-off restarts the full duration and reschedules with the system")
    func repeatTimer() async {
        let world = World(route: Outputs.route(Outputs.airPods))
        let id = await runningTimer(world)
        world.now.value += 300
        world.scheduler.emit([id: .alerting])
        world.scheduler.emit([:])
        #expect(world.notifier.shown?.secondaryAction == "Repeat")
        world.notifier.tap(.secondary)
        await world.timers.pendingWork?.value
        #expect(!world.player.isPlaying)
        #expect(world.scheduler.calls.filter { $0 == "scheduleTimer \(id) 300" }.count == 2)
        #expect(world.timers.timers[0].remaining(at: world.now.value) == 300)
    }

    @Test("Repeat on the iOS timer screen lets AlarmKit count down itself")
    func repeatViaSystem() async {
        let world = World(route: .speaker)
        let id = await runningTimer(world)
        world.now.value += 300
        world.scheduler.emit([id: .alerting])
        world.scheduler.emit([id: .countdown])
        await world.timers.pendingWork?.value
        #expect(world.scheduler.calls.filter { $0.hasPrefix("scheduleTimer") }.count == 1)
        #expect(world.timers.timers[0].remaining(at: world.now.value) == 300)
    }

    @Test("Stop from the Lock Screen notification removes the timer")
    func stop() async {
        let world = World(route: Outputs.route(Outputs.airPods))
        let id = await runningTimer(world)
        world.scheduler.emit([id: .alerting])
        world.scheduler.emit([:])
        world.notifier.tap(.stop)
        #expect(!world.player.isPlaying)
        #expect(world.timers.timers.isEmpty)
    }

    @Test("Resuming a paused timer is not mistaken for Repeat")
    func timerResumeNotRepeat() async {
        let world = World()
        await world.timers.start(duration: 120, label: "", sound: .none)
        let id = world.timers.timers[0].id
        world.timers.pause(id)
        world.scheduler.emit([id: .paused])
        world.now.value += 30
        world.timers.resume(id)
        world.scheduler.emit([id: .countdown])
        #expect(world.timers.timers[0].remaining(at: world.now.value) == 120)
    }

    @Test("Cancel button cancels the most recently started timer")
    func cancelLatest() async {
        let world = World()
        let model = TimersModel(store: world.timers, previewer: world.previewer)
        #expect(!model.canCancel)
        await world.timers.start(duration: 300, label: "", sound: .none)
        await world.timers.start(duration: 180, label: "", sound: .none)
        let latest = world.timers.timers[1].id
        #expect(model.canCancel)
        model.cancelLatest()
        #expect(world.timers.timers.map(\.duration) == [300])
        #expect(world.scheduler.calls.last == "cancelTimer \(latest)")
    }

    @Test("Watcher sees running timers and alarms together")
    func watcher() async {
        let world = World(alarms: [Alarm(time: AlarmTime(hour: 7, minute: 0))])
        await world.timers.start(duration: 30, label: "", sound: .none)
        let upcoming = world.alarms.upcomingDue(after: world.now.value) + world.timers.upcomingDue(after: world.now.value)
        let next = DueAlarmWatcher.nextDue(upcoming)
        #expect(next?.ids == [world.timers.timers[0].id])
        #expect(world.timers.upcomingDue(after: world.now.value + 30).isEmpty)
    }
}
