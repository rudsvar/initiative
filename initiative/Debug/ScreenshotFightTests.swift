#if DEBUG
import XCTest
@testable import initiative

/// The screenshots depend on the fight being in this state.
final class ScreenshotFightTests: XCTestCase {

    func testItIsBromsTurnInRoundThree() {
        let session = ScreenshotFight.make()
        XCTAssertEqual(session.name, "Dragon's Lair")
        XCTAssertEqual(session.roundNumber, 3)
        XCTAssertEqual(session.currentCombatant?.name, "Brom")
        XCTAssertEqual(session.combatants.map(\.name), ["Cael", "Young Red Dragon", "Aria", "Cultist Fanatic", "Cultist", "Brom", "Wren"])
    }

    func testNextAsksOnlyForWrensDeathSave() {
        let prompts = ScreenshotFight.make().pendingTurnPrompts()
        XCTAssertEqual(prompts.map(\.title), ["Death save"])
        XCTAssertEqual(prompts.first?.combatantName, "Wren")
    }

    func testPlayerViewShowsEveryHealthBand() {
        let bands = ScreenshotFight.make().combatants.map { StatusBand.health(current: $0.currentHP!, max: $0.maxHP!).label }
        XCTAssertEqual(Set(bands), ["Healthy", "Wounded", "Critical", "Dead"])
    }

    func testTheFightShowsADeadFollowerAndAWoundedDragon() {
        let session = ScreenshotFight.make()
        func member(_ name: String) -> Combatant { session.combatants.first { $0.name == name }! }
        XCTAssertTrue(member("Cultist").isDead)
        XCTAssertTrue(member("Wren").isDying)
        XCTAssertTrue(member("Aria").isConcentrating)
        XCTAssertEqual(member("Aria").temporaryHP, 8)
        XCTAssertLessThan(member("Young Red Dragon").currentHP!, member("Young Red Dragon").maxHP!)
    }
}
#endif
