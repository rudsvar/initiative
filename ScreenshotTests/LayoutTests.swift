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
