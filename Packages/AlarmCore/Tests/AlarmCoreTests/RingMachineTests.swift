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

    func request(sound: AlarmSound = .tone(.beacon), canSnooze: Bool = true, at date: Date? = nil) -> RingRequest {
        RingRequest(alarmID: id, sound: sound, canSnooze: canSnooze, occurrence: date ?? occurrence)
    }

    func ringing(_ env: RingEnvironment) -> RingState {
        var state = RingState()
        _ = RingMachine.reduce(&state, .alarmDue(request()), env)
        return state
    }

    @Test("Headphones connected → tone plays on them")
    func headphonesConnected() {
        var state = RingState()
        let effects = RingMachine.reduce(&state, .alarmDue(request()), headphones)
        #expect(effects == [.playTone(.beacon, on: Outputs.airPods), .scheduleAutoStop(id)])
        #expect(state.isRinging)
    }

    @Test("No headphones, vibrate only")
    func vibrateOnly() {
        var state = RingState()
        let effects = RingMachine.reduce(&state, .alarmDue(request()), noHeadphones)
        #expect(effects == [.startVibration, .scheduleAutoStop(id)])
    }

    @Test("No headphones, do nothing → dismissed silently")
    func doNothingCase() {
        var state = RingState()
        let effects = RingMachine.reduce(&state, .alarmDue(request()), doNothing)
        #expect(effects == [.stopSystemAlarm(id), .alarmFinished(id)])
        #expect(!state.isRinging)
    }

    @Test("Duplicate due for the same occurrence is ignored")
    func idempotent() {
        var state = ringing(headphones)
        #expect(RingMachine.reduce(&state, .alarmDue(request()), headphones).isEmpty)
        _ = RingMachine.reduce(&state, .stopRequested, headphones)
        #expect(RingMachine.reduce(&state, .alarmDue(request()), headphones).isEmpty)
    }

    @Test("A new occurrence (after snooze) rings again and re-decides the outcome")
    func snoozeThenRingAgain() {
        var state = ringing(headphones)
        let snoozed = RingMachine.reduce(&state, .snoozeRequested, headphones)
        #expect(snoozed == [.stopTone, .cancelAutoStop, .snoozeSystemAlarm(id), .alarmSnoozed(id)])
        let later = occurrence.addingTimeInterval(9 * 60)
        let effects = RingMachine.reduce(&state, .alarmDue(request(at: later)), noHeadphones)
        #expect(effects == [.startVibration, .scheduleAutoStop(id)])
    }

    @Test("Due for the id that is already ringing is ignored, whatever its occurrence")
    func alreadyRinging() {
        var state = ringing(headphones)
        let later = occurrence.addingTimeInterval(5 * 60)
        #expect(RingMachine.reduce(&state, .alarmDue(request(at: later)), headphones).isEmpty)
    }

    @Test("Late duplicate after Stop (AlarmKit + watcher) is ignored within the window")
    func lateDuplicate() {
        var state = ringing(headphones)
        _ = RingMachine.reduce(&state, .stopRequested, headphones)
        let late = occurrence.addingTimeInterval(2)
        #expect(RingMachine.reduce(&state, .alarmDue(request(at: late)), headphones).isEmpty)
    }

    @Test("Short timer Repeat (< duplicate window) rings again")
    func shortRepeat() {
        var state = ringing(headphones)
        _ = RingMachine.reduce(&state, .snoozeRequested, headphones)
        let effects = RingMachine.reduce(&state, .alarmDue(request(at: occurrence.addingTimeInterval(5))), headphones)
        #expect(effects.contains(.playTone(.beacon, on: Outputs.airPods)))
    }

    @Test("Snooze is ignored when disabled for the alarm")
    func snoozeDisabled() {
        var state = RingState()
        _ = RingMachine.reduce(&state, .alarmDue(request(canSnooze: false)), headphones)
        #expect(RingMachine.reduce(&state, .snoozeRequested, headphones).isEmpty)
        #expect(state.isRinging)
    }

    @Test("Stop ends output, dismisses system alarm and finishes occurrence")
    func stop() {
        var state = ringing(headphones)
        let effects = RingMachine.reduce(&state, .stopRequested, headphones)
        #expect(effects == [.stopTone, .cancelAutoStop, .stopSystemAlarm(id), .alarmFinished(id)])
    }

    @Test("Stop from lock screen (system) ends output without re-stopping")
    func systemStop() {
        var state = ringing(headphones)
        let effects = RingMachine.reduce(&state, .systemStopped(id), headphones)
        #expect(effects == [.stopTone, .cancelAutoStop, .alarmFinished(id)])
    }

    @Test("Snooze from lock screen (system)")
    func systemSnooze() {
        var state = ringing(noHeadphones)
        #expect(RingMachine.reduce(&state, .systemSnoozed(id), noHeadphones) == [.stopVibration, .cancelAutoStop, .alarmSnoozed(id)])
    }

    @Test("Auto stop after 15 minutes")
    func autoStop() {
        var state = ringing(noHeadphones)
        let effects = RingMachine.reduce(&state, .autoStopElapsed(id), noHeadphones)
        #expect(effects == [.stopVibration, .cancelAutoStop, .stopSystemAlarm(id), .alarmFinished(id)])
    }

    @Test("Headphones removed while ringing → stop tone, then vibrate (never speaker)")
    func headphonesRemoved() {
        var state = ringing(headphones)
        let effects = RingMachine.reduce(&state, .environmentChanged, noHeadphones)
        #expect(effects == [.stopTone, .startVibration])
        #expect(!effects.contains { if case .playTone = $0 { true } else { false } })
    }

    @Test("Headphones removed while ringing with Do nothing → silent but still alerting")
    func headphonesRemovedDoNothing() {
        var state = ringing(headphones)
        #expect(RingMachine.reduce(&state, .environmentChanged, doNothing) == [.stopTone])
        #expect(state.isRinging)
    }

    @Test("Headphones removed while ringing with iPhone Speaker ticked → continues on the speaker")
    func headphonesRemovedSpeaker() {
        var state = ringing(headphones)
        let speaker = RingEnvironment(route: .speaker, settings: AlarmSettings(selection: Selections.anyPlusSpeaker))
        let effects = RingMachine.reduce(&state, .environmentChanged, speaker)
        #expect(effects == [.stopTone, .playTone(.beacon, on: Outputs.speaker)])
    }

    @Test("Headphones reconnected while on speaker → moves to headphones")
    func speakerToHeadphones() {
        var state = RingState()
        let speaker = RingEnvironment(route: .speaker, settings: AlarmSettings(selection: Selections.anyPlusSpeaker))
        _ = RingMachine.reduce(&state, .alarmDue(request()), speaker)
        let back = RingEnvironment(route: Outputs.route(Outputs.airPods), settings: AlarmSettings(selection: Selections.anyPlusSpeaker))
        #expect(RingMachine.reduce(&state, .environmentChanged, back) == [.stopTone, .playTone(.beacon, on: Outputs.airPods)])
    }

    @Test("Unticked Bluetooth speaker takes over while on ticked iPhone speaker → stop and fallback")
    func bluetoothSpeakerTakesOver() {
        var state = RingState()
        let settings = AlarmSettings(selection: DeviceSelection(anyHeadphones: false, devices: [Outputs.airPods.uid, AudioOutput.builtInSpeakerID]))
        _ = RingMachine.reduce(&state, .alarmDue(request()), RingEnvironment(route: .speaker, settings: settings))
        let effects = RingMachine.reduce(&state, .environmentChanged, RingEnvironment(route: Outputs.route(Outputs.jbl), settings: settings))
        #expect(effects == [.stopTone, .startVibration])
    }

    @Test("Ticked Bluetooth speaker takes over while on ticked iPhone speaker → moves there")
    func tickedBluetoothSpeaker() {
        var state = RingState()
        let settings = AlarmSettings(selection: Selections.airPodsJblSpeaker)
        _ = RingMachine.reduce(&state, .alarmDue(request()), RingEnvironment(route: .speaker, settings: settings))
        let effects = RingMachine.reduce(&state, .environmentChanged, RingEnvironment(route: Outputs.route(Outputs.jbl), settings: settings))
        #expect(effects == [.stopTone, .playTone(.beacon, on: Outputs.jbl)])
    }

    @Test("Multi-output route vibrates even with ticked speaker")
    func multiOutput() {
        var state = RingState()
        let env = RingEnvironment(route: Outputs.route(Outputs.jbl, Outputs.speaker), settings: AlarmSettings(selection: Selections.anyPlusSpeaker))
        #expect(RingMachine.reduce(&state, .alarmDue(request()), env) == [.startVibration, .scheduleAutoStop(id)])
    }

    @Test("Headphones reconnected while vibrating → tone starts")
    func headphonesReconnected() {
        var state = ringing(noHeadphones)
        let effects = RingMachine.reduce(&state, .environmentChanged, headphones)
        #expect(effects == [.stopVibration, .playTone(.beacon, on: Outputs.airPods)])
    }

    @Test("Sound None with headphones vibrates")
    func soundNone() {
        var state = RingState()
        let effects = RingMachine.reduce(&state, .alarmDue(request(sound: .none)), headphones)
        #expect(effects == [.startVibration, .scheduleAutoStop(id)])
    }

    @Test("A second alarm replaces the ringing one")
    func secondAlarm() {
        var state = ringing(headphones)
        let other = UUID()
        let effects = RingMachine.reduce(
            &state, .alarmDue(RingRequest(alarmID: other, sound: .tone(.harp), canSnooze: true, occurrence: occurrence)), headphones
        )
        #expect(effects == [
            .stopTone, .cancelAutoStop, .stopSystemAlarm(id), .alarmFinished(id),
            .playTone(.harp, on: Outputs.airPods), .scheduleAutoStop(other),
        ])
    }

    @Test("Events for other alarms while idle do nothing except finishing")
    func idleEvents() {
        var state = RingState()
        #expect(RingMachine.reduce(&state, .stopRequested, headphones).isEmpty)
        #expect(RingMachine.reduce(&state, .environmentChanged, headphones).isEmpty)
        #expect(RingMachine.reduce(&state, .systemSnoozed(id), headphones) == [.alarmSnoozed(id)])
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

    @Test("Unchanged alerting emits nothing")
    func unchanged() {
        let result = SystemAlarmTransitions.events(from: [a: .alerting], to: [a: .alerting])
        #expect(result.due.isEmpty && result.events.isEmpty)
    }
}
