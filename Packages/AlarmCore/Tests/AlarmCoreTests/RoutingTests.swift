import Foundation
import Testing
@testable import AlarmCore

enum Selections {
    static let any = DeviceSelection.anyHeadphones
    static let onlyAirPods = DeviceSelection(anyHeadphones: false, devices: [Outputs.airPods.uid])
    static let onlySony = DeviceSelection(anyHeadphones: false, devices: [Outputs.sony.uid])
    static let anyPlusSpeaker = DeviceSelection(anyHeadphones: true, devices: [AudioOutput.builtInSpeakerID])
    static let airPodsJblSpeaker = DeviceSelection(
        anyHeadphones: false, devices: [Outputs.airPods.uid, Outputs.jbl.uid, AudioOutput.builtInSpeakerID]
    )
}

@Suite("Output classification & device permit-list")
struct RoutingTests {
    @Test("Only headphone kinds are headphones", arguments: OutputKind.allCases)
    func classification(kind: OutputKind) {
        let expected: Set<OutputKind> = [.wiredHeadphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .usbAudio]
        #expect(kind.isHeadphone == expected.contains(kind))
    }

    @Test("Default: speaker and AirPlay are not permitted")
    func defaults() {
        #expect(AlarmSettings().permittedOutput(in: .speaker) == nil)
        #expect(AlarmSettings().permittedOutput(in: Outputs.route(Outputs.airPlay)) == nil)
    }

    @Test("Mixed route containing a speaker is never used, even if the speaker is ticked")
    func mixedRoute() {
        let settings = AlarmSettings(selection: Selections.anyPlusSpeaker)
        #expect(settings.permittedOutput(in: Outputs.route(Outputs.airPods, Outputs.speaker)) == nil)
    }

    @Test("Unselected Bluetooth device is not permitted; selected one is")
    func unselected() {
        let settings = AlarmSettings(selection: Selections.onlyAirPods)
        #expect(settings.permittedOutput(in: Outputs.route(Outputs.jbl)) == nil)
        #expect(settings.permittedOutput(in: Outputs.route(Outputs.airPods)) == Outputs.airPods)
    }

    @Test("Selected Bluetooth speaker and ticked iPhone speaker are permitted")
    func nonHeadphoneDevices() {
        let settings = AlarmSettings(selection: Selections.airPodsJblSpeaker)
        #expect(settings.permittedOutput(in: Outputs.route(Outputs.jbl)) == Outputs.jbl)
        #expect(settings.permittedOutput(in: .speaker)?.kind == .builtInSpeaker)
        #expect(settings.permittedOutput(in: Outputs.route(Outputs.sony)) == nil)
    }

    @Test("iPhone speaker is matched by kind, whatever its port UID")
    func speakerByKind() {
        let odd = AudioOutput(uid: "Built-In Speaker 42", name: "Speaker", kind: .builtInSpeaker)
        let settings = AlarmSettings(selection: Selections.anyPlusSpeaker)
        #expect(settings.permittedOutput(in: AudioRoute(outputs: [odd])) == odd)
    }

    @Test("Any Headphones permits wired and Bluetooth headphones")
    func any() {
        #expect(AlarmSettings().permittedOutput(in: Outputs.route(Outputs.wired)) == Outputs.wired)
        #expect(AlarmSettings().permittedOutput(in: Outputs.route(Outputs.sony)) == Outputs.sony)
    }

    @Test("Ticking a headphone leaves Any; unticking the last returns to Any")
    func selectionRules() {
        var settings = AlarmSettings()
        settings.toggle(Outputs.airPods)
        #expect(settings.selection == Selections.onlyAirPods)
        settings.toggle(Outputs.airPods)
        #expect(settings.selection == Selections.any)
    }

    @Test("Ticking a non-headphone keeps Any Headphones")
    func nonHeadphoneKeepsAny() {
        var settings = AlarmSettings()
        settings.toggle(.iPhoneSpeaker)
        #expect(settings.selection == Selections.anyPlusSpeaker)
    }

    @Test("Several devices of different kinds")
    func severalDevices() {
        var settings = AlarmSettings()
        settings.remember(Outputs.route(Outputs.jbl), at: .distantPast)
        settings.toggle(Outputs.airPods)
        settings.toggle(Outputs.jbl)
        settings.toggle(.iPhoneSpeaker)
        #expect(settings.selection == Selections.airPodsJblSpeaker)
    }

    @Test("Ticking Any again unticks specific headphones but keeps other devices")
    func anyAgain() {
        var settings = AlarmSettings(knownDevices: [KnownDevice(output: Outputs.airPods, lastSeen: .distantPast)])
        settings.toggle(Outputs.airPods)
        settings.toggle(.iPhoneSpeaker)
        settings.toggleAnyHeadphones()
        #expect(settings.selection == Selections.anyPlusSpeaker)
    }

    @Test("Any Headphones cannot be unticked when nothing else is ticked")
    func anyCannotBeEmpty() {
        var settings = AlarmSettings()
        settings.toggleAnyHeadphones()
        #expect(settings.selection == Selections.any)
        settings.toggle(.iPhoneSpeaker)
        settings.toggleAnyHeadphones()
        #expect(settings.selection == DeviceSelection(anyHeadphones: false, devices: [AudioOutput.builtInSpeakerID]))
    }

    @Test("Forgetting removes from list and selection; the iPhone speaker cannot be forgotten")
    func forget() {
        var settings = AlarmSettings()
        settings.remember(Outputs.route(Outputs.airPods), at: .distantPast)
        settings.toggle(Outputs.airPods)
        settings.forget(Outputs.airPods.uid)
        #expect(settings.knownDevices.isEmpty)
        #expect(settings.selection == Selections.any)
        settings.toggle(.iPhoneSpeaker)
        settings.forget(AudioOutput.builtInSpeakerID)
        #expect(settings.isSelected(AudioOutput.builtInSpeakerID))
    }

    @Test("Remembering stores every device except speaker/receiver and updates last-seen")
    func remember() {
        var settings = AlarmSettings()
        #expect(settings.remember(.speaker, at: .distantPast) == false)
        settings.remember(Outputs.route(Outputs.sony), at: Date(timeIntervalSince1970: 1))
        settings.remember(Outputs.route(Outputs.sony), at: Date(timeIntervalSince1970: 2))
        settings.remember(Outputs.route(Outputs.airPlay), at: Date(timeIntervalSince1970: 3))
        #expect(settings.knownDevices.map(\.id) == [Outputs.sony.uid, Outputs.airPlay.uid])
        #expect(settings.knownDevices.first?.lastSeen == Date(timeIntervalSince1970: 2))
    }

    @Test("Fallback options are Vibrate Only and Do Nothing")
    func fallbackOptions() {
        #expect(NoHeadphonesFallback.allCases.map(\.displayName) == ["Vibrate Only", "Do Nothing"])
        #expect(AlarmSettings().fallback == .vibrateOnly)
    }
}

@Suite("Settings migration")
struct SettingsMigrationTests {
    func decode(_ json: String) throws -> AlarmSettings {
        try JSONDecoder().decode(AlarmSettings.self, from: Data(json.utf8))
    }

    @Test("Legacy 'specific' selection and knownHeadphones")
    func legacySpecific() throws {
        let settings = try decode("""
        {"selection":{"specific":{"_0":["AA:BB:01"]}},"fallback":"doNothing",
         "knownHeadphones":[{"output":{"uid":"AA:BB:01","name":"AirPods Pro","kind":"bluetoothA2DP"},"lastSeen":0}]}
        """)
        #expect(settings.selection == Selections.onlyAirPods)
        #expect(settings.fallback == .doNothing)
        #expect(settings.knownDevices.map(\.id) == ["AA:BB:01"])
    }

    @Test("Legacy 'any' selection")
    func legacyAny() throws {
        #expect(try decode(#"{"selection":{"any":{}},"fallback":"vibrateOnly","knownHeadphones":[]}"#).selection == Selections.any)
    }

    @Test("Migration from Play on Speaker")
    func playOnSpeaker() throws {
        let settings = try decode(#"{"selection":{"any":{}},"fallback":"playOnSpeaker","knownHeadphones":[]}"#)
        #expect(settings.fallback == .vibrateOnly)
        #expect(settings.selection == Selections.anyPlusSpeaker)
    }

    @Test("Current format round-trips")
    func roundTrip() throws {
        let settings = AlarmSettings(
            selection: Selections.airPodsJblSpeaker, fallback: .doNothing,
            knownDevices: [KnownDevice(output: Outputs.jbl, lastSeen: Date(timeIntervalSince1970: 5))]
        )
        let decoded = try JSONDecoder().decode(AlarmSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded == settings)
    }
}

@Suite("Ring outcome policy (table)")
struct RingOutcomePolicyTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let sound: AlarmSound
        let route: AudioRoute
        let selection: DeviceSelection
        let fallback: NoHeadphonesFallback
        let expected: RingOutcome
        var testDescription: String { "\(sound) \(route.outputs.map(\.name)) \(selection) \(fallback)" }
    }

    static let cases: [Case] = {
        let beacon = AlarmSound.tone(.beacon)
        let airPods = Outputs.route(Outputs.airPods)
        let speakerOutput = AudioRoute.speaker.outputs[0]
        return [
            Case(sound: beacon, route: airPods, selection: Selections.any, fallback: .vibrateOnly, expected: .playTone(.beacon, on: Outputs.airPods)),
            Case(sound: beacon, route: airPods, selection: Selections.onlyAirPods, fallback: .doNothing, expected: .playTone(.beacon, on: Outputs.airPods)),
            Case(sound: beacon, route: airPods, selection: Selections.onlySony, fallback: .vibrateOnly, expected: .vibrate),
            Case(sound: beacon, route: airPods, selection: Selections.onlySony, fallback: .doNothing, expected: .silent),
            Case(sound: beacon, route: .speaker, selection: Selections.any, fallback: .vibrateOnly, expected: .vibrate),
            Case(sound: beacon, route: .speaker, selection: Selections.any, fallback: .doNothing, expected: .silent),
            Case(sound: beacon, route: .speaker, selection: Selections.anyPlusSpeaker, fallback: .doNothing, expected: .playTone(.beacon, on: speakerOutput)),
            Case(sound: beacon, route: Outputs.route(Outputs.jbl), selection: Selections.airPodsJblSpeaker, fallback: .vibrateOnly, expected: .playTone(.beacon, on: Outputs.jbl)),
            Case(sound: beacon, route: Outputs.route(Outputs.jbl), selection: Selections.onlyAirPods, fallback: .vibrateOnly, expected: .vibrate),
            Case(sound: beacon, route: Outputs.route(Outputs.airPlay), selection: Selections.anyPlusSpeaker, fallback: .vibrateOnly, expected: .vibrate),
            Case(sound: beacon, route: Outputs.route(Outputs.airPods, Outputs.speaker), selection: Selections.anyPlusSpeaker, fallback: .vibrateOnly, expected: .vibrate),
            Case(sound: beacon, route: AudioRoute(outputs: []), selection: Selections.any, fallback: .doNothing, expected: .silent),
            Case(sound: .none, route: airPods, selection: Selections.any, fallback: .doNothing, expected: .vibrate),
            Case(sound: .none, route: .speaker, selection: Selections.any, fallback: .doNothing, expected: .silent),
            Case(sound: .none, route: .speaker, selection: Selections.anyPlusSpeaker, fallback: .doNothing, expected: .vibrate),
        ]
    }()

    @Test("Outcome", arguments: cases)
    func outcome(_ c: Case) {
        let settings = AlarmSettings(selection: c.selection, fallback: c.fallback)
        #expect(RingOutcomePolicy.outcome(sound: c.sound, route: c.route, settings: settings) == c.expected)
    }

    @Test("Speaker safety: a non-headphone output plays only when ticked", arguments: OutputKind.allCases.filter { !$0.isHeadphone })
    func speakerSafety(kind: OutputKind) {
        let output = AudioOutput(uid: "x", name: "x", kind: kind)
        let route = AudioRoute(outputs: [output])
        for ticked in [false, true] {
            for fallback in NoHeadphonesFallback.allCases {
                let selection = DeviceSelection(anyHeadphones: true, devices: ticked ? [output.selectionID] : [])
                let settings = AlarmSettings(selection: selection, fallback: fallback)
                let outcome = RingOutcomePolicy.outcome(sound: .tone(.beacon), route: route, settings: settings)
                if case .playTone = outcome, !ticked { Issue.record("Tone would play on unticked \(kind)") }
                #expect((RingOutcomePolicy.previewOutput(route: route, settings: settings) != nil) == ticked)
            }
        }
    }

    @Test("Speaker safety: unticked headphones never play when Any Headphones is off")
    func unselectedHeadphones() {
        for fallback in NoHeadphonesFallback.allCases {
            let settings = AlarmSettings(selection: Selections.onlyAirPods, fallback: fallback)
            #expect(RingOutcomePolicy.previewOutput(route: Outputs.route(Outputs.sony), settings: settings) == nil)
        }
    }
}
