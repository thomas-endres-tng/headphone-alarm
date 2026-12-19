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
        XCTAssertEqual(label.value as? String, "Alarm", "Default label must be a placeholder")
        label.tap()
        label.typeText("Gym")
        app.buttons["saveAlarm"].tap()

        let row = app.staticTexts["Gym"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["No Alarms"].exists)

        row.tap()
        XCTAssertTrue(app.navigationBars["Edit Alarm"].waitForExistence(timeout: 5))
        app.buttons["repeatRow"].tap()
        XCTAssertTrue(app.buttons["Every Monday"].waitForExistence(timeout: 5))
        app.buttons["Every Monday"].tap()
        app.buttons["Every Wednesday"].tap()
        app.navigationBars["Repeat"].buttons.firstMatch.tap()
        XCTAssertTrue(text(of: app.buttons["repeatRow"]).contains("Mon Wed"))
        app.buttons["saveAlarm"].tap()
        XCTAssertTrue(app.staticTexts["Gym, Mon Wed"].waitForExistence(timeout: 5))

        let toggle = app.switches.firstMatch
        XCTAssertEqual(toggle.value as? String, "1")
        flip(toggle)
        XCTAssertEqual(toggle.value as? String, "0")

        app.staticTexts["Gym, Mon Wed"].tap()
        XCTAssertTrue(app.buttons["deleteAlarm"].waitForExistence(timeout: 5))
        app.buttons["deleteAlarm"].tap()
        XCTAssertTrue(app.staticTexts["No Alarms"].waitForExistence(timeout: 5))
    }

    func testSettingsDevicesFallbackAndTestSound() {
        app.launchArguments = ["-ui-testing", "-demo-data", "-no-headphones"]
        app.launch()

        app.buttons["settingsButton"].tap()
        let airPods = app.buttons["device-demo-airpods"]
        XCTAssertTrue(airPods.waitForExistence(timeout: 5))
        XCTAssertTrue(airPods.isSelected)
        XCTAssertTrue(app.buttons["device-demo-jbl"].isSelected)
        XCTAssertFalse(app.buttons["anyHeadphones"].isSelected)

        app.buttons["testSound"].tap()
        XCTAssertTrue(app.staticTexts["testSoundMessage"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["testSoundMessage"].label, "No selected device connected")

        let speaker = app.buttons["device-builtInSpeaker"]
        reveal(speaker).tap()
        XCTAssertTrue(speaker.isSelected)
        let currentOutput = app.descendants(matching: .any).matching(identifier: "currentOutput").firstMatch
        XCTAssertTrue(text(of: reveal(currentOutput)).contains("iPhone Speaker"), text(of: currentOutput))

        // The fallback section is below the fold; List rows only exist once scrolled into view.
        reveal(app.buttons["fallback-doNothing"]).tap()
        XCTAssertTrue(app.buttons["fallback-doNothing"].isSelected)
        XCTAssertFalse(reveal(app.buttons["fallback-vibrateOnly"]).isSelected)

        reveal(app.buttons["anyHeadphones"]).tap()
        XCTAssertTrue(app.buttons["anyHeadphones"].isSelected)
        XCTAssertTrue(reveal(speaker).isSelected, "Non-headphone devices stay ticked")
    }

    /// Label and value, because rows like "Repeat" expose their value separately.
    private func text(of element: XCUIElement) -> String {
        [element.label, element.value as? String].compactMap { $0 }.joined(separator: " ")
    }

    /// Scrolls (down, then up) until the element is on screen; returns it for chaining.
    @discardableResult
    private func reveal(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        for swipe in [{ self.app.swipeUp() }, { self.app.swipeDown() }] {
            for _ in 0..<5 {
                if element.exists && element.isHittable { return element }
                swipe()
            }
        }
        XCTAssertTrue(element.exists && element.isHittable, "Could not scroll to \(element)", file: file, line: line)
        return element
    }

    /// Taps a switch and falls back to its knob area if the first tap did not toggle it.
    private func flip(_ toggle: XCUIElement) {
        let before = toggle.value as? String
        toggle.tap()
        if toggle.value as? String == before {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)).tap()
        }
    }
}
