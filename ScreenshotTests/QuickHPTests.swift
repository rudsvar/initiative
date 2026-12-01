import XCTest

/// Tapping a heart on the roster opens the quick HP sheet: type an amount, then
/// − for damage or + for heal. Needs a running app, so it shares the `screenshots`
/// scheme and CI does not run it.
final class QuickHPTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-screenshot", "fight", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["Next Turn"].waitForExistence(timeout: 15))
    }

    private func row(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }

    /// The heart sits at the right of the row, above the current HP.
    private func tapHeart(of name: String) {
        let row = row(name)
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.80, dy: 0.28)).tap()
    }

    private func type(_ amount: String) {
        let field = app.textFields["Amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 15), "the keyboard is not up")
        // Typing replaces the number that is there: it starts selected.
        Thread.sleep(forTimeInterval: 0.5)
        app.typeText(amount)
    }

    /// Waits for the row to show the HP, as the screen updates a moment after the tap.
    private func assertHP(_ hp: String, file: StaticString = #filePath, line: UInt = #line) {
        let row = row("Hale")
        let shown = expectation(for: NSPredicate(format: "label CONTAINS %@", hp), evaluatedWith: row)
        XCTAssertEqual(XCTWaiter().wait(for: [shown], timeout: 10), .completed, "Hale shows \(row.label)", file: file, line: line)
    }

    func testTheHeartOpensTheSheetAndDamageAppliesTheTypedAmount() {
        assertHP("35/52")
        tapHeart(of: "Hale")
        type("5")
        app.buttons["Damage"].tap()
        assertHP("30/52")
    }

    func testPlusHealsTheTypedAmount() {
        tapHeart(of: "Hale")
        type("10")
        app.buttons["Heal"].tap()
        assertHP("45/52")
    }

    func testHealingPastMaxAsksFirst() {
        tapHeart(of: "Hale")
        type("40")
        app.buttons["Heal"].tap()
        XCTAssertTrue(app.buttons["Cap at max"].waitForExistence(timeout: 15))
        app.buttons["Cap at max"].tap()
        assertHP("52/52")
    }

    /// Damage to a concentrating combatant raises the check, asked once the sheet has gone.
    func testDamageToAConcentratingCombatantAsksForTheCheck() {
        tapHeart(of: "Aria")
        type("9")
        if let folder = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] {
            try? XCUIScreen.main.screenshot().pngRepresentation
                .write(to: URL(fileURLWithPath: folder).appendingPathComponent("quick-hp-sheet.png"))
        }
        app.buttons["Damage"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "concentration")).firstMatch
            .waitForExistence(timeout: 15), "no concentration check")
    }
}
