import Foundation
import Testing
@testable import AlarmCore

@MainActor
@Suite("Live route evaluation (on-device bug, iOS 27)")
struct LiveRouteTests {
    @Test("Headphones connected while no notification was delivered still play")
    func staleRoute() {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0))
        let world = World(alarms: [alarm], route: .speaker)
        // iOS switched to AirPods but never notified the (inactive) audio session.
        world.routeProvider.currentRoute = Outputs.route(Outputs.airPods)
        world.scheduler.emit([alarm.id: .alerting])
        #expect(world.player.played.first?.output == Outputs.airPods)
        #expect(world.settings.settings.knownDevices.map(\.id) == [Outputs.airPods.uid])
    }

    @Test("Device appears when Settings opens")
    func settingsRefresh() {
        let world = World(route: .speaker)
        let model = SettingsModel(store: world.settings, routes: world.routes, previewer: world.previewer)
        world.routeProvider.currentRoute = Outputs.route(Outputs.airPods)
        model.refresh()
        #expect(model.devices.first { $0.id == Outputs.airPods.uid }?.isConnected == true)
        #expect(model.currentAlarmOutputName == "AirPods Pro")
    }

    @Test("Preview reads the live route")
    func previewRefresh() {
        let world = World(route: .speaker)
        world.routeProvider.currentRoute = Outputs.route(Outputs.wired)
        #expect(world.previewer.preview(.tone(.harp)) == .played)
        #expect(world.player.played.first?.output == Outputs.wired)
    }

    @Test("Decision hook reports event, route and effects")
    func decisionHook() {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0))
        let world = World(alarms: [alarm], route: Outputs.route(Outputs.airPods))
        var decisions: [(RingEvent, AudioRoute, [RingEffect])] = []
        world.ring.onDecision = { decisions.append(($0, $1, $2)) }
        world.scheduler.emit([alarm.id: .alerting])
        let due = decisions.first { if case .alarmDue = $0.0 { true } else { false } }
        #expect(due?.1 == Outputs.route(Outputs.airPods))
        #expect(due?.2.contains(.playTone(.beacon, on: Outputs.airPods)) == true)
    }
}

@MainActor
@Suite("Scheduling errors are visible")
struct SchedulingErrorTests {
    func model(_ world: World) -> AlarmListModel {
        AlarmListModel(store: world.alarms, timers: world.timers, summary: RepeatSummary(), timeFormatter: AlarmTimeFormatter())
    }

    @Test("System refuses an alarm → banner; recovery hides it")
    func showAndRecover() async {
        let world = World()
        world.scheduler.scheduleError = .failed("Invalid sound")
        await world.alarms.save(Alarm(time: AlarmTime(hour: 7, minute: 0)))
        #expect(model(world).schedulingErrorMessage == "iOS could not schedule the alarm: Invalid sound")
        world.scheduler.scheduleError = nil
        await world.alarms.save(Alarm(time: AlarmTime(hour: 8, minute: 0)))
        #expect(model(world).schedulingErrorMessage == nil)
    }

    @Test("Timer errors are shown too; missing permission keeps its own banner")
    func timersAndPermission() async {
        let world = World()
        world.scheduler.scheduleError = .limitReached
        await world.timers.start(duration: 60, label: "", sound: .none)
        #expect(model(world).schedulingErrorMessage?.contains("limit") == true)

        let denied = World()
        denied.scheduler.scheduleError = .notAuthorized
        await denied.alarms.save(Alarm(time: AlarmTime(hour: 7, minute: 0)))
        #expect(model(denied).schedulingErrorMessage == nil)
    }
}

@MainActor
@Suite("Diagnostics")
struct DiagnosticsTests {
    @Test("Shows raw route, decision and system alarm states")
    func lines() async {
        let world = World(route: Outputs.route(Outputs.jbl))
        await world.alarms.save(Alarm(time: AlarmTime(hour: 7, minute: 0)))
        let model = DiagnosticsModel(
            routes: world.routes, settings: world.settings, alarms: world.alarms, timers: world.timers,
            ring: world.ring, scheduler: world.scheduler, now: { world.now.value }
        )
        let values = Dictionary(uniqueKeysWithValues: model.lines.map { ($0.title, $0.value) })
        #expect(values["Route"]?.contains("JBL Flip [bluetoothA2DP]") == true)
        #expect(values["Plays on"] == "JBL Flip")
        #expect(values["System alarms"]?.contains("scheduled") == true)
        #expect(values["Enabled alarms"] == "1 of 1")
        world.routeProvider.currentRoute = .speaker
        model.refresh()
        let refreshed = Dictionary(uniqueKeysWithValues: model.lines.map { ($0.title, $0.value) })
        #expect(refreshed["Plays on"] == "nothing → Vibrate Only")
    }
}
