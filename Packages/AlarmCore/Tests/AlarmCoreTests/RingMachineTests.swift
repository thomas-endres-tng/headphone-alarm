import Foundation
import Testing
@testable import AlarmCore

@Suite("Ring state machine")
struct RingMachineTests {
    let id = UUID()
    let occurrence = Date(timeIntervalSince1970: 1_000_020)
    let headphones = RingEnvironment(route: Outputs.route(Outputs.airPods), settings: AlarmSettings())
    let noHeadphones = RingEnvironment(route: .speaker, settings: AlarmSettings(fallback: .vibrateOnly))
    let doNothing = RingEnvironment(route: .speaker, settings: AlarmSettings(fallback: .doNothing))
    let speakerTicked = RingEnvironment(route: .speaker, settings: AlarmSettings(selection: Selections.anyPlusSpeaker))

    func request(sound: AlarmSound = .tone(.beacon), canSnooze: Bool = true, at date: Date? = nil, system: Bool = false) -> RingRequest {
        RingRequest(alarmID: id, sound: sound, canSnooze: canSnooze, occurrence: date ?? occurrence, hasSystemAlert: system)
    }

    func ringing(_ env: RingEnvironment, system: Bool = false) -> RingState {
        var state = RingState()
        _ = RingMachine.reduce(&state, .alarmDue(request(system: system)), env)
        return state
    }

    // MARK: Outcome at due time (app-owned ringing, e.g. safety-net watcher)

    @Test("Headphones connected (watcher, no system alert) → tone on them + notification")
    func headphonesConnected() {
        var state = RingState()
        let effects = RingMachine.reduce(&state, .alarmDue(request()), headphones)
        #expect(effects == [.playTone(.beacon, on: Outputs.airPods), .showRingingNotification(id), .scheduleAutoStop(id)])
        #expect(state.isRinging)
    }

    @Test("No selected device, vibrate only, no system alert → own vibration")
    func vibrateOnly() {
        var state = RingState()
        let effects = RingMachine.reduce(&state, .alarmDue(request()), noHeadphones)
        #expect(effects == [.startVibration, .showRingingNotification(id), .scheduleAutoStop(id)])
    }

    @Test("Do nothing → system alert dismissed at once, finished")
    func doNothingCase() {
        var state = RingState()
        #expect(RingMachine.reduce(&state, .alarmDue(request(system: true)), doNothing) == [.stopSystemAlarm(id), .alarmFinished(id)])
        #expect(!state.isRinging)
    }

    @Test("Sound None with headphones vibrates")
    func soundNone() {
        var state = RingState()
        let effects = RingMachine.reduce(&state, .alarmDue(request(sound: .none)), headphones)
        #expect(effects == [.startVibration, .showRingingNotification(id), .scheduleAutoStop(id)])
    }

    // MARK: Hand-off from the iOS alarm alert (device log 2026-12-19)

    @Test("Hand-off: system alert + headphones → release alert, play in AirPods, notify")
    func handOff() {
        var state = RingState()
        let effects = RingMachine.reduce(&state, .alarmDue(request(system: true)), headphones)
        #expect(effects == [
            .releaseSystemAlert(id), .playTone(.beacon, on: Outputs.airPods),
            .showRingingNotification(id), .scheduleAutoStop(id),
        ])
        #expect(state.ringing?.systemAlertActive == false)
    }

    @Test("Vibrate Only with system alert → keep the iOS alarm screen, no own vibration")
    func keepSystemAlert() {
        var state = RingState()
        #expect(RingMachine.reduce(&state, .alarmDue(request(system: true)), noHeadphones) == [.scheduleAutoStop(id)])
        #expect(state.ringing?.systemAlertActive == true)
    }

    @Test("Replay of device log: alert, hand-off, transient speaker route, back to AirPods")
    func logReplay() {
        let settings = AlarmSettings(fallback: .doNothing)
        let airPods = RingEnvironment(route: Outputs.route(Outputs.airPods), settings: settings)
        let speaker = RingEnvironment(route: .speaker, settings: settings)
        var state = RingState()
        // 11:56:00.013 AlarmKit alerting with AirPods active
        _ = RingMachine.reduce(&state, .alarmDue(request(system: true)), airPods)
        // Our own release echoes as a system stop — must not end the ringing.
        #expect(RingMachine.reduce(&state, .systemStopped(id), airPods).isEmpty)
        #expect(state.isRinging)
        // 11:56:01 alert teardown flips the route to the speaker → silent for a moment …
        #expect(RingMachine.reduce(&state, .environmentChanged, speaker) == [.stopTone])
        // … and back to the AirPods → the tone resumes there.
        #expect(RingMachine.reduce(&state, .environmentChanged, airPods) == [.playTone(.beacon, on: Outputs.airPods)])
        #expect(state.isRinging)
    }

    @Test("While the system alert is active, only a tone triggers a hand-off")
    func systemAlertReevaluation() {
        var state = ringing(noHeadphones, system: true)
        #expect(RingMachine.reduce(&state, .environmentChanged, noHeadphones).isEmpty)
        let effects = RingMachine.reduce(&state, .environmentChanged, headphones)
        #expect(effects == [.releaseSystemAlert(id), .playTone(.beacon, on: Outputs.airPods), .showRingingNotification(id)])
        #expect(state.ringing?.systemAlertActive == false)
    }

    @Test("Watcher fired first, then AlarmKit alert appears → release it")
    func lateAlertReleased() {
        var state = ringing(headphones)
        #expect(RingMachine.reduce(&state, .alarmDue(request(system: true)), headphones) == [.releaseSystemAlert(id)])
    }

    @Test("Watcher vibrating, then AlarmKit alert appears → adopt it")
    func lateAlertAdopted() {
        var state = ringing(noHeadphones)
        #expect(RingMachine.reduce(&state, .alarmDue(request(system: true)), noHeadphones) == [.stopVibration, .hideRingingNotification])
        #expect(state.ringing?.systemAlertActive == true)
    }

    // MARK: Stop / Snooze

    @Test("Stop after hand-off ends own output; the system alarm is already gone")
    func stopOwned() {
        var state = ringing(headphones, system: true)
        #expect(RingMachine.reduce(&state, .stopRequested, headphones) == [.stopTone, .hideRingingNotification, .cancelAutoStop, .alarmFinished(id)])
    }

    @Test("Stop while the system alert is active stops the system alarm")
    func stopSystem() {
        var state = ringing(noHeadphones, system: true)
        #expect(RingMachine.reduce(&state, .stopRequested, noHeadphones) == [.cancelAutoStop, .stopSystemAlarm(id), .alarmFinished(id)])
    }

    @Test("Stop from the iOS alarm screen")
    func systemStop() {
        var state = ringing(noHeadphones, system: true)
        #expect(RingMachine.reduce(&state, .systemStopped(id), noHeadphones) == [.cancelAutoStop, .alarmFinished(id)])
    }

    @Test("Snooze after hand-off → source must reschedule")
    func snoozeOwned() {
        var state = ringing(headphones, system: true)
        let effects = RingMachine.reduce(&state, .snoozeRequested, headphones)
        #expect(effects == [.stopTone, .hideRingingNotification, .cancelAutoStop, .alarmSnoozed(id, needsReschedule: true)])
    }

    @Test("Snooze from the iOS alarm screen → AlarmKit counts down itself")
    func snoozeSystem() {
        var state = ringing(noHeadphones, system: true)
        #expect(RingMachine.reduce(&state, .snoozeRequested, noHeadphones) == [.cancelAutoStop, .snoozeSystemAlarm(id), .alarmSnoozed(id, needsReschedule: false)])
        var other = ringing(noHeadphones, system: true)
        #expect(RingMachine.reduce(&other, .systemSnoozed(id), noHeadphones) == [.cancelAutoStop, .alarmSnoozed(id, needsReschedule: false)])
    }

    @Test("A new occurrence after snooze rings again and re-decides the outcome")
    func snoozeThenRingAgain() {
        var state = ringing(headphones)
        _ = RingMachine.reduce(&state, .snoozeRequested, headphones)
        let later = occurrence.addingTimeInterval(9 * 60)
        let effects = RingMachine.reduce(&state, .alarmDue(request(at: later, system: true)), noHeadphones)
        #expect(effects == [.scheduleAutoStop(id)])
        #expect(state.ringing?.systemAlertActive == true)
    }

    @Test("Snooze is ignored when disabled for the alarm")
    func snoozeDisabled() {
        var state = RingState()
        _ = RingMachine.reduce(&state, .alarmDue(request(canSnooze: false)), headphones)
        #expect(RingMachine.reduce(&state, .snoozeRequested, headphones).isEmpty)
        #expect(state.isRinging)
    }

    @Test("Auto stop after 15 minutes")
    func autoStop() {
        var state = ringing(noHeadphones)
        #expect(RingMachine.reduce(&state, .autoStopElapsed(id), noHeadphones) == [.stopVibration, .hideRingingNotification, .cancelAutoStop, .alarmFinished(id)])
    }

    // MARK: Duplicates

    @Test("Duplicate due for the same occurrence after Stop is ignored")
    func idempotent() {
        var state = ringing(headphones)
        _ = RingMachine.reduce(&state, .stopRequested, headphones)
        #expect(RingMachine.reduce(&state, .alarmDue(request(at: occurrence.addingTimeInterval(2))), headphones).isEmpty)
    }

    @Test("Replay of device log 13:47/13:48: same alarm one minute later rings again")
    func nextMinuteRings() {
        var state = RingState()
        let first = Date(timeIntervalSince1970: 1_000_020.013)
        _ = RingMachine.reduce(&state, .alarmDue(request(at: first, system: true)), headphones)
        _ = RingMachine.reduce(&state, .alarmDue(request(at: first.addingTimeInterval(0.04))), headphones) // watcher
        _ = RingMachine.reduce(&state, .stopRequested, headphones)
        let second = first.addingTimeInterval(59.997)
        let effects = RingMachine.reduce(&state, .alarmDue(request(at: second, system: true)), headphones)
        #expect(effects.contains(.releaseSystemAlert(id)))
        #expect(effects.contains(.playTone(.beacon, on: Outputs.airPods)))
        // The watcher reporting the same occurrence 3 s late is still a duplicate.
        _ = RingMachine.reduce(&state, .stopRequested, headphones)
        #expect(RingMachine.reduce(&state, .alarmDue(request(at: second.addingTimeInterval(3.2))), headphones).isEmpty)
    }

    @Test("Due for the id that is already ringing is ignored when nothing changes")
    func alreadyRinging() {
        var state = ringing(headphones)
        #expect(RingMachine.reduce(&state, .alarmDue(request(at: occurrence.addingTimeInterval(300))), headphones).isEmpty)
    }

    @Test("Short timer Repeat (< duplicate window) rings again")
    func shortRepeat() {
        var state = ringing(headphones)
        _ = RingMachine.reduce(&state, .snoozeRequested, headphones)
        let effects = RingMachine.reduce(&state, .alarmDue(request(at: occurrence.addingTimeInterval(5))), headphones)
        #expect(effects.contains(.playTone(.beacon, on: Outputs.airPods)))
    }

    // MARK: Route changes while ringing (app-owned)

    @Test("Headphones removed → stop tone, vibrate (never speaker)")
    func headphonesRemoved() {
        var state = ringing(headphones)
        #expect(RingMachine.reduce(&state, .environmentChanged, noHeadphones) == [.stopTone, .startVibration])
    }

    @Test("Headphones removed with Do nothing → silent but still ringing")
    func headphonesRemovedDoNothing() {
        var state = ringing(headphones)
        #expect(RingMachine.reduce(&state, .environmentChanged, doNothing) == [.stopTone])
        #expect(state.isRinging)
    }

    @Test("Headphones reconnected while vibrating → tone starts")
    func headphonesReconnected() {
        var state = ringing(noHeadphones)
        #expect(RingMachine.reduce(&state, .environmentChanged, headphones) == [.stopVibration, .playTone(.beacon, on: Outputs.airPods)])
    }

    @Test("Headphones removed with iPhone Speaker ticked → continues on the speaker")
    func headphonesRemovedSpeaker() {
        var state = ringing(headphones)
        #expect(RingMachine.reduce(&state, .environmentChanged, speakerTicked) == [.stopTone, .playTone(.beacon, on: Outputs.speaker)])
    }

    @Test("Unticked Bluetooth speaker takes over while on ticked iPhone speaker → stop and fallback")
    func bluetoothSpeakerTakesOver() {
        var state = RingState()
        let settings = AlarmSettings(selection: DeviceSelection(anyHeadphones: false, devices: [Outputs.airPods.uid, AudioOutput.builtInSpeakerID]))
        _ = RingMachine.reduce(&state, .alarmDue(request()), RingEnvironment(route: .speaker, settings: settings))
        let effects = RingMachine.reduce(&state, .environmentChanged, RingEnvironment(route: Outputs.route(Outputs.jbl), settings: settings))
        #expect(effects == [.stopTone, .startVibration])
    }

    @Test("Ticked Bluetooth speaker takes over → moves there")
    func tickedBluetoothSpeaker() {
        var state = RingState()
        let settings = AlarmSettings(selection: Selections.airPodsJblSpeaker)
        _ = RingMachine.reduce(&state, .alarmDue(request()), RingEnvironment(route: .speaker, settings: settings))
        let effects = RingMachine.reduce(&state, .environmentChanged, RingEnvironment(route: Outputs.route(Outputs.jbl), settings: settings))
        #expect(effects == [.stopTone, .playTone(.beacon, on: Outputs.jbl)])
    }

    @Test("A second alarm replaces the ringing one")
    func secondAlarm() {
        var state = ringing(headphones)
        let other = UUID()
        let effects = RingMachine.reduce(
            &state, .alarmDue(RingRequest(alarmID: other, sound: .tone(.harp), canSnooze: true, occurrence: occurrence)), headphones
        )
        #expect(effects == [
            .stopTone, .hideRingingNotification, .cancelAutoStop, .alarmFinished(id),
            .playTone(.harp, on: Outputs.airPods), .showRingingNotification(other), .scheduleAutoStop(other),
        ])
    }

    @Test("Events while idle")
    func idleEvents() {
        var state = RingState()
        #expect(RingMachine.reduce(&state, .stopRequested, headphones).isEmpty)
        #expect(RingMachine.reduce(&state, .environmentChanged, headphones).isEmpty)
        #expect(RingMachine.reduce(&state, .systemSnoozed(id), headphones) == [.alarmSnoozed(id, needsReschedule: false)])
        #expect(RingMachine.reduce(&state, .systemStopped(id), headphones) == [.alarmFinished(id)])
    }
}

@Suite("System alarm transitions")
struct SystemAlarmTransitionTests {
    let a = UUID()

    @Test("Entering alerting is due")
    func due() {
        let result = SystemAlarmTransitions.events(from: [a: .scheduled], to: [a: .alerting])
        #expect(result.due == [a])
        #expect(result.events.isEmpty)
    }

    @Test("Alerting → countdown is a snooze")
    func snooze() {
        #expect(SystemAlarmTransitions.events(from: [a: .alerting], to: [a: .countdown]).events == [.systemSnoozed(a)])
    }

    @Test("Alerting → scheduled (repeating) or removed (one-time) is a stop")
    func stop() {
        #expect(SystemAlarmTransitions.events(from: [a: .alerting], to: [a: .scheduled]).events == [.systemStopped(a)])
        #expect(SystemAlarmTransitions.events(from: [a: .alerting], to: [:]).events == [.systemStopped(a)])
    }

    @Test("A snooze countdown ended from the Lock Screen is a stop; pausing/scheduled changes are not")
    func vanished() {
        #expect(SystemAlarmTransitions.events(from: [a: .countdown], to: [:]).events == [.systemStopped(a)])
        #expect(SystemAlarmTransitions.events(from: [a: .countdown], to: [a: .scheduled]).events == [.systemStopped(a)])
        #expect(SystemAlarmTransitions.events(from: [a: .scheduled], to: [:]).events.isEmpty)
        #expect(SystemAlarmTransitions.events(from: [a: .countdown], to: [a: .paused]).events.isEmpty)
        #expect(SystemAlarmTransitions.events(from: [a: .paused], to: [a: .countdown]).events.isEmpty)
    }

    @Test("Unchanged alerting emits nothing")
    func unchanged() {
        let result = SystemAlarmTransitions.events(from: [a: .alerting], to: [a: .alerting])
        #expect(result.due.isEmpty && result.events.isEmpty)
    }
}
