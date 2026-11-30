import XCTest

/// Back goes one screen back, to wherever the screen was opened from. Needs a
/// running app, so these share the `screenshots` scheme and CI does not run them.
final class NavigationTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-screenshot", "menu", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "missing: \(element)")
        element.tap()
    }

    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// The combat screen's own back button, the only one with the log beside it.
    private func leaveCombat() {
        XCTAssertTrue(app.buttons["Next Turn"].waitForExistence(timeout: 15))
        tap(app.buttons["Back"])
    }

    private func assertScreen(_ title: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 15), "not on \(title)", file: file, line: line)
    }

    func testBackFromAFreshSessionReturnsToNewSession() {
        tap(button(containing: "New Session"))
        tap(button(containing: "Fresh Session"))
        leaveCombat()
        assertScreen("New Session")
    }

    func testBackFromAnEncounterAndASavedSessionReturnsToTheirLists() {
        tap(button(containing: "New Session"))
        tap(button(containing: "Goblin Ambush"))
        leaveCombat()
        assertScreen("New Session")

        // On to the main menu, then in again through the saved session.
        tap(app.navigationBars["New Session"].buttons.firstMatch)
        tap(button(containing: "Load Session"))
        tap(button(containing: "combatants"))
        leaveCombat()
        assertScreen("Load Session")
    }
}
