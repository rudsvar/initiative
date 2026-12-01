import XCTest

/// Takes the store screenshots by tapping through a debug build. Not part of the
/// normal tests: it has its own scheme, run by `scripts/screenshots.sh`.
final class ScreenshotTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    /// `scene` is `fight` or `menu`. A launch argument overrides the saved theme.
    private func launch(_ scene: String, theme: String = "abyssal") {
        app = XCUIApplication()
        // A fixed language and region, so numbers are written the same on any Mac.
        app.launchArguments = ["-screenshot", scene, "-selectedTheme", theme,
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    private func save(_ name: String) throws {
        let folder = try XCTUnwrap(ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], "SCREENSHOT_DIR is not set")
        // Let sheet and navigation animations settle.
        Thread.sleep(forTimeInterval: 1.5)
        try XCUIScreen.main.screenshot().pngRepresentation
            .write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "missing: \(element)")
        element.tap()
    }

    /// The first button whose label contains `text`: rows are buttons whose label
    /// joins everything they show.
    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func test1Combat() throws {
        launch("fight")
        XCTAssertTrue(app.buttons["Next Turn"].waitForExistence(timeout: 15))
        try save("1-combat")
    }

    func test2DeathSave() throws {
        launch("fight")
        tap(app.buttons["Next Turn"])
        XCTAssertTrue(app.staticTexts["Death save"].waitForExistence(timeout: 15))
        try save("2-death-save")
    }

    func test3Dragon() throws {
        launch("fight")
        XCTAssertTrue(app.buttons["Next Turn"].waitForExistence(timeout: 15))
        tap(app.staticTexts["Young Red Dragon"].firstMatch)
        XCTAssertTrue(app.staticTexts["Initiative"].waitForExistence(timeout: 15))
        try save("3-dragon")
        app.swipeUp()
        try save("3-dragon-scrolled")
    }

    func test4PlayerView() throws {
        launch("fight")
        tap(app.buttons["Show Player View"])
        try save("4-player-view")
    }

    func test5Encounters() throws {
        launch("menu")
        tap(button(containing: "Encounters"))
        XCTAssertTrue(app.navigationBars["Encounters"].waitForExistence(timeout: 15))
        try save("5-encounters")
    }

    func test6Creatures() throws {
        launch("menu")
        tap(button(containing: "Creatures"))
        XCTAssertTrue(app.navigationBars["Creatures"].waitForExistence(timeout: 15))
        try save("6-creatures")
    }

    func test7CombatLightTheme() throws {
        launch("fight", theme: "parchment")
        XCTAssertTrue(app.buttons["Next Turn"].waitForExistence(timeout: 15))
        try save("7-combat-light")
    }

    /// The same fight in the other themes, to choose store screenshots from.
    func test8CombatInOtherThemes() throws {
        // `ThemeIdentifier` raw values. Abyssal and Parchment are taken above.
        let themes = ["tavernCandlelight", "inkAndCinnabar", "slateAndBrass", "verdigris", "nightshade",
                      "highContrast", "vellum", "colorblindDark", "colorblindLight"]
        for theme in themes {
            launch("fight", theme: theme)
            XCTAssertTrue(app.buttons["Next Turn"].waitForExistence(timeout: 15))
            try save("8-combat-\(theme)")
            app.terminate()
        }
    }

    func test9Appearance() throws {
        launch("menu")
        tap(button(containing: "Appearance"))
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 15))
        try save("9-appearance")
    }

    /// The theme picker with a light theme selected, for a store image with a light page.
    func test9bAppearanceLight() throws {
        launch("menu", theme: "parchment")
        tap(button(containing: "Appearance"))
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 15))
        try save("9-appearance-light")
    }
}
