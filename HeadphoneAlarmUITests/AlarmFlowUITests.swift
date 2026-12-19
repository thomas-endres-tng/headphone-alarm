import XCTest

@MainActor
final class AlarmFlowUITests: XCTestCase {
    private let app = XCUIApplication()

    func testEmptyStateShowsNoAlarms() {
        app.launchArguments = ["-ui-testing"]
        app.launch()
        XCTAssertTrue(app.staticTexts["No Alarms"].waitForExistence(timeout: 5))
    }

    func testAddEditToggleDelete() {
        app.launchArguments = ["-ui-testing"]
        app.launch()

        app.buttons["addAlarm"].tap()
        XCTAssertTrue(app.navigationBars["Add Alarm"].waitForExistence(timeout: 5))
        let label = app.textFields["labelField"]
        label.tap()
        label.typeText("Gym")
        app.buttons["saveAlarm"].tap()

        let row = app.staticTexts["Gym"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["No Alarms"].exists)

        row.tap()
        XCTAssertTrue(app.navigationBars["Edit Alarm"].waitForExistence(timeout: 5))
        app.buttons["Repeat"].tap()
        app.buttons["Every Monday"].tap()
        app.buttons["Every Wednesday"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Mon Wed"].waitForExistence(timeout: 5))
        app.buttons["saveAlarm"].tap()
        XCTAssertTrue(app.staticTexts["Gym, Mon Wed"].waitForExistence(timeout: 5))

        let toggle = app.switches.firstMatch
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")

        app.staticTexts["Gym, Mon Wed"].tap()
        app.buttons["deleteAlarm"].tap()
        XCTAssertTrue(app.staticTexts["No Alarms"].waitForExistence(timeout: 5))
    }

    func testSettingsFallbackAndTestSoundWithoutHeadphones() {
        app.launchArguments = ["-ui-testing", "-demo-data", "-no-headphones"]
        app.launch()

        app.buttons["settingsButton"].tap()
        XCTAssertTrue(app.staticTexts["Alarm Devices"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["AirPods Pro"].isSelected)
        XCTAssertTrue(app.buttons["JBL Flip 6"].isSelected)

        app.buttons["testSound"].tap()
        XCTAssertTrue(app.staticTexts["No selected device connected"].waitForExistence(timeout: 5))

        app.buttons["iPhone Speaker"].tap()
        XCTAssertTrue(app.buttons["iPhone Speaker"].isSelected)
        XCTAssertTrue(app.staticTexts["iPhone Speaker"].waitForExistence(timeout: 2))

        app.buttons["Do Nothing"].tap()
        XCTAssertTrue(app.buttons["Do Nothing"].isSelected)
        XCTAssertFalse(app.buttons["Vibrate Only"].isSelected)

        app.buttons["Any Headphones"].tap()
        XCTAssertTrue(app.buttons["Any Headphones"].isSelected)
    }
}
