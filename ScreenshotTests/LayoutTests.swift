import XCTest

/// Layout rules that only a running app can check.
final class LayoutTests: XCTestCase {

    private func assertTitleStaysClearOfTheButtons(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshot", "fight"]
        // In the environment: a launch argument with an apostrophe arrives mangled.
        app.launchEnvironment = ["SCREENSHOT_NAME": name]
        app.launch()
        let title = app.textFields.matching(NSPredicate(format: "value == %@", name)).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 15),
                      "no title field named \(name); fields: \(app.textFields.allElementsBoundByIndex.map { $0.value as? String ?? "-" })",
                      file: file, line: line)
        guard title.exists else { return }
        // The buttons sit in a capsule that reaches a little past their own frames.
        let gap: CGFloat = 12
        XCTAssertGreaterThanOrEqual(title.frame.minX, app.buttons["Log"].frame.maxX + gap,
                                    "title runs into the left buttons", file: file, line: line)
        XCTAssertLessThanOrEqual(title.frame.maxX, app.buttons["Show Player View"].frame.minX - gap,
                                 "title runs into the right buttons", file: file, line: line)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func launchFight() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshot", "fight"]
        app.launch()
        XCTAssertTrue(app.buttons["Next Turn"].waitForExistence(timeout: 15))
        return app
    }

    /// Player view's words take more room than the numbers, so a name may wrap,
    /// but it is never cut off: it keeps its width, or it gets taller.
    func testPlayerViewDoesNotCutOffALongName() {
        let app = launchFight()
        let name = app.staticTexts["Young Red Dragon"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 15))
        let before = name.frame
        app.buttons["Show Player View"].tap()
        XCTAssertTrue(app.buttons["Show DM View"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 1)
        let after = name.frame
        XCTAssertTrue(after.width >= before.width - 1 || after.height > before.height * 1.5,
                      "cut off: \(before.size) became \(after.size)")
    }

    /// The store screenshots show the whole fight, with no row behind the turn
    /// buttons. Meant for the screenshot phones, which have 6.3 and 6.9-inch screens.
    func testTheScreenshotFightFitsAboveTheTurnButtons() {
        let app = launchFight()
        for view in ["DM", "player"] {
            let last = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Wren")).firstMatch
            XCTAssertTrue(last.waitForExistence(timeout: 15))
            XCTAssertLessThanOrEqual(last.frame.maxY, app.buttons["Next Turn"].frame.minY,
                                     "\(view) view: the last row is behind the turn buttons")
            if view == "DM" {
                app.buttons["Show Player View"].tap()
                Thread.sleep(forTimeInterval: 1)
            }
        }
    }

    func testABuiltInEncounterNameStaysClearOfTheButtons() {
        assertTitleStaysClearOfTheButtons("The Wyrm's Approach")
    }

    func testAVeryLongNameStaysClearOfTheButtons() {
        assertTitleStaysClearOfTheButtons("The Long Night Beneath the Old Stone Bridge")
    }

    func testAShortNameStaysClearOfTheButtons() {
        assertTitleStaysClearOfTheButtons("Lair")
    }
}
