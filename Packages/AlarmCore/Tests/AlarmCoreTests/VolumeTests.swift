import Foundation
import Testing
@testable import AlarmCore

@Suite("Alarm volume plan")
struct AlarmVolumeTests {
    @Test("Device louder → scale down; quieter → raise the device volume", arguments: [
        (0.3, 0.6, nil, 0.5),
        (0.5, 1.0, nil, 0.5),
        (1.0, 1.0, nil, 1.0),
        (1.0, 0.15, 1.0, 1.0),
        (0.8, 0.2, 0.8, 1.0),
        (0.01, 1.0, nil, 0.05),
    ] as [(Double, Double, Double?, Double)])
    func plan(target: Double, device: Double, raise: Double?, gain: Double) {
        let plan = AlarmVolume.plan(target: target, deviceVolume: device)
        #expect(plan.systemVolume == raise)
        #expect(abs(plan.gain - gain) < 0.0001)
    }

    @Test("Fallback boost is capped at 4×")
    func boost() {
        #expect(AlarmVolume.boostGain(target: 1, deviceVolume: 0.15) == 4)
        #expect(abs(AlarmVolume.boostGain(target: 0.6, deviceVolume: 0.3) - 2) < 0.0001)
        #expect(AlarmVolume.boostGain(target: 0.3, deviceVolume: 0.6) == 0.5)
    }

    @Test("Default 100 %, persisted, older settings decode to 100 %")
    func persistence() throws {
        #expect(AlarmSettings().alarmVolume == 1)
        var settings = AlarmSettings()
        settings.setAlarmVolume(0.4)
        let decoded = try JSONDecoder().decode(AlarmSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.alarmVolume == 0.4)
        let legacy = try JSONDecoder().decode(AlarmSettings.self, from: Data(#"{"selection":{"any":{}},"fallback":"vibrateOnly","knownHeadphones":[]}"#.utf8))
        #expect(legacy.alarmVolume == 1)
    }
}

@MainActor
@Suite("Alarm volume in ringing, previews and Settings")
struct AlarmVolumeIntegrationTests {
    let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0))

    func world(volume: Double, device: Double) -> World {
        var settings = AlarmSettings()
        settings.setAlarmVolume(volume)
        let world = World(alarms: [alarm], settings: settings, route: Outputs.route(Outputs.airPods))
        world.deviceVolume.outputVolume = device
        return world
    }

    @Test("Device louder than alarm volume: alarm plays at 30 % of full volume, device untouched")
    func scaleDown() {
        let world = world(volume: 0.3, device: 0.6)
        world.scheduler.emit([alarm.id: .alerting])
        #expect(abs((world.player.played.first?.volume ?? 0) - 0.5) < 0.0001)
        #expect(world.deviceVolume.sets.isEmpty)
    }

    @Test("Low sleeping volume: device raised to full volume and restored after Stop")
    func raiseAndRestore() {
        let world = world(volume: 1, device: 0.15)
        world.scheduler.emit([alarm.id: .alerting])
        #expect(world.deviceVolume.outputVolume == 1)
        #expect(world.player.played.first?.volume == 1)
        world.ring.stop()
        #expect(world.deviceVolume.sets == [1, 0.15])
        #expect(world.deviceVolume.outputVolume == 0.15)
    }

    @Test("Restored after Snooze too, not on intermediate route flips")
    func restoreOnlyAtEnd() {
        let world = world(volume: 1, device: 0.15)
        world.scheduler.emit([alarm.id: .alerting])
        world.routeProvider.change(to: .speaker)
        world.routeProvider.change(to: Outputs.route(Outputs.airPods))
        #expect(world.deviceVolume.sets == [1])
        world.ring.snooze()
        #expect(world.deviceVolume.sets == [1, 0.15])
    }

    @Test("Raising not possible → tone boosted 4×")
    func boostFallback() {
        let world = world(volume: 1, device: 0.15)
        world.deviceVolume.canSet = false
        world.scheduler.emit([alarm.id: .alerting])
        #expect(world.player.played.first?.volume == 4)
    }

    @Test("Timers use the same volume")
    func timerVolume() async {
        var settings = AlarmSettings()
        settings.setAlarmVolume(0.5)
        let world = World(settings: settings, route: Outputs.route(Outputs.airPods))
        await world.timers.start(duration: 60, label: "", sound: .tone(.pulse))
        world.scheduler.emit([world.timers.timers[0].id: .alerting])
        #expect(world.player.played.first?.volume == 0.5)
    }

    @Test("Settings: percent, persisted; preview boosts without changing the device volume")
    func settingsModel() {
        let world = World(route: Outputs.route(Outputs.airPods))
        world.deviceVolume.outputVolume = 0.3
        let model = SettingsModel(store: world.settings, routes: world.routes, previewer: world.previewer)
        #expect(model.alarmVolumeText == "100%")
        model.setAlarmVolume(0.6)
        #expect(model.alarmVolumeText == "60%")
        model.previewVolume()
        #expect(abs((world.player.played.last?.volume ?? 0) - 2) < 0.0001)
        #expect(world.deviceVolume.sets.isEmpty)
        #expect(SettingsStore(repository: world.settingsRepository).settings.alarmVolume == 0.6)
    }
}
