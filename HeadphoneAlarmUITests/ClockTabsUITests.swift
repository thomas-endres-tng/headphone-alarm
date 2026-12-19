import XCTest

@MainActor
final class ClockTabsUITests: XCTestCase {
    private let app = XCUIApplication()

    func testStartScreenHasClockTabsAndOpensOnAlarms() {
        app.launchArguments = ["-ui-testing"]
        app.launch()
        for tab in ["Alarms", "Stopwatch", "Timers"] {
            XCTAssertTrue(app.tabBars.buttons[tab].waitForExistence(timeout: 5))
        }
        XCTAssertTrue(app.tabBars.buttons["Alarms"].isSelected)
    }

    func testStopwatchStartLapStopReset() {
        app.launchArguments = ["-ui-testing"]
        app.launch()
        app.tabBars.buttons["Stopwatch"].tap()
        let primary = app.buttons["stopwatchPrimary"]
        let secondary = app.buttons["stopwatchSecondary"]
        XCTAssertEqual(primary.label, "Start")
        XCTAssertFalse(secondary.isEnabled)

        primary.tap()
        XCTAssertEqual(primary.label, "Stop")
        secondary.tap()
        XCTAssertTrue(app.staticTexts["Lap 2"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Lap 1"].exists)

        primary.tap()
        XCTAssertEqual(secondary.label, "Reset")
        secondary.tap()
        XCTAssertFalse(app.staticTexts["Lap 1"].exists)
        XCTAssertEqual(secondary.label, "Lap")
    }

    func testStopwatchKeepsRunningAcrossTabs() {
        app.launchArguments = ["-ui-testing"]
        app.launch()
        app.tabBars.buttons["Stopwatch"].tap()
        app.buttons["stopwatchPrimary"].tap()
        app.tabBars.buttons["Alarms"].tap()
        app.tabBars.buttons["Stopwatch"].tap()
        XCTAssertEqual(app.buttons["stopwatchPrimary"].label, "Stop")
    }

    func testStartPauseAndCancelTimer() {
        app.launchArguments = ["-ui-testing"]
        app.launch()
        app.tabBars.buttons["Timers"].tap()
        app.buttons["startTimer"].tap()
        let pause = app.buttons["Pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["15 min"].exists)

        pause.tap()
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 2))

        app.buttons["Resume"].swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssertFalse(app.buttons["Resume"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.staticTexts["Recents"].exists)
        XCTAssertFalse(app.buttons["cancelTimer"].isEnabled)

        app.buttons["startTimer"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["cancelTimer"].isEnabled)
        app.buttons["cancelTimer"].tap()
        XCTAssertFalse(app.buttons["Pause"].waitForExistence(timeout: 1))
    }
}
