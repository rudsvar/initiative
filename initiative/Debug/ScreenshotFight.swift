#if DEBUG
import Foundation

/// The fight shown in the store screenshots: round 3 against a young red dragon
/// and its followers. Damage is chosen so player view shows every health band. The heroes are made up; the creatures are built-ins. It is
/// built with the session's own methods and nothing in it is random.
///
/// It is Brom's turn. The next to act is Wren, who is dying, so pressing Next
/// asks for a death save.
enum ScreenshotFight {

    static func make() -> CombatSession {
        let session = CombatSession()
        session.name = "Dragon's Lair"
        hero("Cael", initiative: 21, maxHP: 29, armorClass: 13, in: session)
        creature("Young Red Dragon", initiative: 18, in: session)
        hero("Aria", initiative: 16, maxHP: 38, armorClass: 16, in: session)
        creature("Cultist Fanatic", initiative: 14, in: session)
        creature("Cultist", initiative: 12, in: session)
        hero("Brom", initiative: 11, maxHP: 52, armorClass: 18, in: session)
        hero("Wren", initiative: 7, maxHP: 31, armorClass: 15, in: session)

        // Up to Brom's turn in round 3.
        while !(session.roundNumber == 3 && session.currentCombatant?.name == "Brom") {
            session.nextTurn()
        }

        func id(_ name: String) -> UUID { session.combatants.first { $0.name == name }!.id }
        func add(_ effect: Effect, to name: String) { session.addEffect(effect, to: id(name)) }

        session.applyDamage(to: id("Cultist"), amount: 99)

        session.applyDamage(to: id("Young Red Dragon"), amount: 101)
        add(Effect(name: "Breath Weapon", durationType: .untilRollSucceeds(at: .startOfTurn, hint: "5 or 6 on a d6"), kind: .cooldown), to: "Young Red Dragon")

        session.applyDamage(to: id("Cultist Fanatic"), amount: 35)
        add(Effect(name: "Prone", durationType: .untilRemoved), to: "Cultist Fanatic")

        session.applyDamage(to: id("Cael"), amount: 17)
        add(Effect(name: "Frightened", durationType: .untilRollSucceeds(at: .endOfTurn, hint: nil)), to: "Cael")

        session.toggleConcentration(for: id("Aria"))
        session.grantTemporaryHP(to: id("Aria"), amount: 8)

        session.applyDamage(to: id("Brom"), amount: 17)
        add(Effect(name: "Burning", durationType: .untilRemoved), to: "Brom")

        // One hit takes Wren down; then one death save made and one failed.
        session.applyDamage(to: id("Wren"), amount: 31)
        let wren = session.combatants.firstIndex { $0.name == "Wren" }!
        session.combatants[wren].deathSaves = DeathSaves(successes: 1, failures: 1)

        return session
    }

    private static func hero(_ name: String, initiative: Int, maxHP: Int, armorClass: Int, in session: CombatSession) {
        session.addCombatant(name: name, initiative: initiative, maxHP: maxHP, armorClass: armorClass, isPlayer: true)
    }

    private static func creature(_ name: String, initiative: Int, in session: CombatSession) {
        let creature = DefaultContent.creature(named: name)!
        session.addCombatant(name: creature.name, initiative: initiative, maxHP: creature.maxHP, armorClass: creature.armorClass)
    }
}
#endif
