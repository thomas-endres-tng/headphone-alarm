import Foundation
import Testing
@testable import AlarmCore

@Suite("Clock duration formatting")
struct ClockDurationFormatterTests {
    let german = ClockDurationFormatter(locale: Locale(identifier: "de_DE"))
    let us = ClockDurationFormatter(locale: Locale(identifier: "en_US"))

    @Test("Initial stopwatch display uses the locale separator")
    func initial() {
        #expect(german.stopwatch(0) == "00:00,00")
        #expect(us.stopwatch(0) == "00:00.00")
    }

    @Test("Over an hour shows hours")
    func overAnHour() {
        #expect(german.stopwatch(3723.456) == "1:02:03,45")
        #expect(german.stopwatch(59.999) == "00:59,99")
    }

    @Test("Countdown rounds up and grows hours", arguments: [
        (300.0, "5:00"), (299.2, "5:00"), (298.9, "4:59"), (3899.0, "1:04:59"), (0.0, "0:00"),
    ])
    func countdown(interval: Double, expected: String) {
        #expect(us.countdown(interval) == expected)
    }

    @Test("Duration labels", arguments: [
        (300.0, "5 min"), (5400.0, "1 hr, 30 min"), (45.0, "45 sec"), (3661.0, "1 hr, 1 min, 1 sec"),
    ])
    func label(interval: Double, expected: String) {
        #expect(us.label(interval) == expected)
    }
}

@Suite("Stopwatch")
struct StopwatchStateTests {
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    @Test("Stop and continue accumulates")
    func stopAndContinue() {
        var state = StopwatchState()
        state.start(at: t0)
        state.stop(at: t0 + 10)
        #expect(state.elapsed(at: t0 + 100) == 10)
        state.start(at: t0 + 100)
        #expect(state.elapsed(at: t0 + 105) == 15)
    }

    @Test("Lap records the current lap; reset clears everything")
    func lapAndReset() {
        var state = StopwatchState()
        state.start(at: t0)
        state.lap(at: t0 + 10)
        state.lap(at: t0 + 18)
        #expect(state.laps == [10, 8])
        #expect(state.currentLap(at: t0 + 20) == 2)
        state.stop(at: t0 + 42)
        state.reset()
        #expect(state.isIdle)
        #expect(state.elapsed(at: t0 + 50) == 0)
    }

    @Test("Reset is ignored while running; lap ignored while stopped")
    func guards() {
        var state = StopwatchState()
        state.lap(at: t0)
        #expect(state.laps.isEmpty)
        state.start(at: t0)
        state.reset()
        #expect(state.isRunning)
    }

    @Test("Fastest and slowest only with at least two completed laps")
    func extremes() {
        var state = StopwatchState()
        state.start(at: t0)
        state.lap(at: t0 + 10)
        #expect(state.lapExtremes == nil)
        state.lap(at: t0 + 18)
        state.lap(at: t0 + 30)
        #expect(state.lapExtremes?.fastest == 1)
        #expect(state.lapExtremes?.slowest == 2)
    }
}

@MainActor
@Suite("Stopwatch model")
struct StopwatchModelTests {
    @Test("Buttons follow the stock states")
    func buttons() {
        let now = MutableNow(Date(timeIntervalSince1970: 0))
        let model = StopwatchModel(storage: InMemoryKeyValueStore(), now: { now.value })
        #expect(model.primaryTitle == "Start")
        #expect(model.secondaryTitle == "Lap")
        #expect(!model.isSecondaryEnabled)
        model.primaryTapped()
        #expect(model.primaryTitle == "Stop")
        #expect(model.secondaryTitle == "Lap")
        #expect(model.isSecondaryEnabled)
        now.value += 5
        model.primaryTapped()
        #expect(model.secondaryTitle == "Reset")
        model.secondaryTapped()
        #expect(model.state.isIdle)
    }

    @Test("Lap rows: newest first with counting lap on top and colours")
    func lapRows() {
        let now = MutableNow(Date(timeIntervalSince1970: 0))
        let model = StopwatchModel(storage: InMemoryKeyValueStore(), formatter: ClockDurationFormatter(locale: Locale(identifier: "de_DE")), now: { now.value })
        model.primaryTapped()
        for seconds in [10.0, 8, 12] {
            now.value += seconds
            model.secondaryTapped()
        }
        now.value += 1
        let rows = model.lapRows(at: now.value)
        #expect(rows.map(\.title) == ["Lap 4", "Lap 3", "Lap 2", "Lap 1"])
        #expect(rows.map(\.highlight) == [.none, .slowest, .fastest, .none])
        #expect(rows.first?.time == "00:01,00")
    }

    @Test("Terminated while running: relaunch keeps counting")
    func relaunch() {
        let storage = InMemoryKeyValueStore()
        let now = MutableNow(Date(timeIntervalSince1970: 0))
        let first = StopwatchModel(storage: storage, now: { now.value })
        first.primaryTapped()
        now.value += 5
        first.secondaryTapped()
        now.value += 60
        let relaunched = StopwatchModel(storage: storage, now: { now.value })
        #expect(relaunched.isRunning)
        #expect(relaunched.elapsed(at: now.value) == 65)
        #expect(relaunched.state.laps == [5])
    }
}

@MainActor
@Suite("Navigation")
struct NavigationTests {
    @Test("First launch opens Alarms; relaunch restores last tab")
    func restore() {
        let storage = InMemoryKeyValueStore()
        let first = NavigationModel(storage: storage)
        #expect(first.selectedTab == .alarms)
        first.selectedTab = .timers
        #expect(NavigationModel(storage: storage).selectedTab == .timers)
    }

    @Test("Tabs in stock order")
    func order() {
        #expect(AppTab.allCases.map(\.title) == ["Alarms", "Stopwatch", "Timers"])
    }
}
