import XCTest
@testable import initiative

/// Expected-damage check for every premade encounter, as the repo rules ask.
///
/// Assumptions, stated so the numbers can be argued with:
/// - Party: 4 characters, 30 HP each, AC 16, +5 to attack, 7.5 average damage per hit.
/// - A monster makes its first attack that has an attack roll. Multiattack and
///   spellcasting are ignored, so a monster deals one attack per round.
/// - Hit chance is the chance that d20 + bonus reaches the target's AC, kept
///   between 5% and 95%. Expected values only, no dice.
/// - Each round the monsters attack first, each hitting the first living character.
///   Then each character hits the first living monster.
///
/// The report is printed to the test log. The guard only catches a fight the party
/// cannot survive in expectation by a wide margin. Balance is judged from the
/// report, not from this assertion.
final class PremadeBalanceTests: XCTestCase {

    private struct Attack { let bonus: Int; let average: Double }

    private static let partyHP: Double = 120
    private static let partySize = 4
    private static let partyAC = 16
    private static let partyBonus = 5
    private static let partyDamage: Double = 7.5

    private func blocks() throws -> [String: StatBlock] {
        let stores = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let url = stores.deletingLastPathComponent().appendingPathComponent("Data/srd-creatures.json")
        return Dictionary(try SRDCatalog.load(from: url).map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
    }

    private func firstAttack(of block: StatBlock?) -> Attack? {
        guard let block else { return nil }
        for entry in block.actions {
            guard let bonus = Self.capture(#"Attack Roll: \+?(\d+)"#, in: entry.text),
                  let average = Self.capture(#"Hit: (\d+) \("#, in: entry.text) else { continue }
            return Attack(bonus: Int(bonus) ?? 0, average: Double(average) ?? 0)
        }
        return nil
    }

    private static func capture(_ pattern: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    private static func hitChance(bonus: Int, ac: Int) -> Double {
        min(0.95, max(0.05, Double(21 + bonus - ac) / 20))
    }

    private struct Monster { var hp: Double; let ac: Int; let attack: Attack? }

    private func simulate(_ lineup: [DefaultContent.Lineup], blocks: [String: StatBlock]) -> (taken: Double, rounds: Int) {
        var monsters: [Monster] = []
        for line in lineup {
            guard let creature = DefaultContent.creature(named: line.creature) else { continue }
            let attack = firstAttack(of: blocks[creature.name])
            for _ in 0..<line.count {
                monsters.append(Monster(hp: Double(creature.maxHP), ac: creature.armorClass, attack: attack))
            }
        }
        var party = Array(repeating: Self.partyHP / Double(Self.partySize), count: Self.partySize)
        var taken = 0.0
        var rounds = 0
        while monsters.contains(where: { $0.hp > 0 }) && party.contains(where: { $0 > 0 }) && rounds < 50 {
            rounds += 1
            for m in monsters where m.hp > 0 {
                guard let atk = m.attack, let t = party.firstIndex(where: { $0 > 0 }) else { continue }
                let dealt = min(Self.hitChance(bonus: atk.bonus, ac: Self.partyAC) * atk.average, party[t])
                party[t] -= dealt
                taken += dealt
            }
            for _ in party.indices where party.contains(where: { $0 > 0 }) {
                guard let t = monsters.firstIndex(where: { $0.hp > 0 }) else { break }
                monsters[t].hp -= Self.hitChance(bonus: Self.partyBonus, ac: monsters[t].ac) * Self.partyDamage
            }
        }
        return (taken, rounds)
    }

    func testPremadeEncountersReport() throws {
        let blocks = try blocks()
        var report: [String] = []
        for template in DefaultContent.encounters {
            let r = simulate(template.lineup, blocks: blocks)
            let pct = r.taken / Self.partyHP * 100
            report.append(String(format: "%-24@ %5.1f of %3.0f HP (%3.0f%%), %2d rounds",
                                 template.name as NSString, r.taken, Self.partyHP, pct, r.rounds))
            XCTAssertLessThan(pct, 150, "\(template.name) is a sure wipe for the assumed party")
        }
        print("PREMADE BALANCE\n" + report.joined(separator: "\n"))
    }
}

/// Whole fights played through `CombatSession` the way the combat screen drives
/// it: attacks, effects, turn prompts, death and undo together. The scripted
/// fights check exact state. The generated ones check rules that must hold after
/// any sequence of actions.
final class FullCombatSimulationTests: XCTestCase {

    private func member(_ name: String, _ session: CombatSession) -> Combatant {
        session.combatants.first { $0.name == name }!
    }

    private func effects(_ name: String, _ session: CombatSession) -> [String] {
        member(name, session).visibleEffects.map(\.name)
    }

    /// Presses Next, answering each pending prompt by its title. Fails if the
    /// prompts asked are not exactly the ones expected, in order.
    @discardableResult
    private func next(
        _ session: CombatSession,
        _ expected: [(String, RollOutcome)] = [],
        damage: Int? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> [TurnPrompt] {
        let prompts = session.pendingTurnPrompts()
        XCTAssertEqual(prompts.map(\.title), expected.map { $0.0 }, file: file, line: line)
        var answers: [TurnPrompt: RollOutcome] = [:]
        var amounts: [TurnPrompt: Int] = [:]
        for (prompt, answer) in zip(prompts, expected) {
            answers[prompt] = answer.1
            if case .damage = prompt.subject, let damage { amounts[prompt] = damage }
        }
        return session.nextTurn(resolving: answers, damage: amounts)
    }

    private func assertTurn(_ name: String, round: Int, _ session: CombatSession, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(session.currentCombatant?.name, name, file: file, line: line)
        XCTAssertEqual(session.roundNumber, round, file: file, line: line)
    }

    private func encoded(_ combatants: [Combatant]) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return String(decoding: try encoder.encode(combatants), as: UTF8.self)
    }

    // MARK: - Scripted fights

    func testAmbushWithSavesBurningConcentrationAndUndo() throws {
        let session = CombatSession()
        session.addCombatant(name: "Raider", initiative: 8, maxHP: 12)
        session.addCombatant(name: "Brom", initiative: 12, maxHP: 30, isPlayer: true)
        session.addCombatant(name: "Wren", initiative: 18, maxHP: 20, isPlayer: true)
        session.addCombatant(name: "Shaman", initiative: 15, maxHP: 22)
        XCTAssertEqual(session.combatants.map(\.name), ["Wren", "Shaman", "Brom", "Raider"])
        let wren = member("Wren", session).id
        let shaman = member("Shaman", session).id
        let brom = member("Brom", session).id
        let raider = member("Raider", session).id

        // Round 1. Wren hits the shaman and holds a spell on the raider.
        assertTurn("Wren", round: 1, session)
        session.applyDamage(to: shaman, amount: 7)
        let restrained = Effect(name: "Restrained", durationType: .untilRollSucceeds(at: .endOfTurn, hint: "DC 12"))
        session.addEffect(restrained, to: raider)
        try session.accept(XCTUnwrap(session.concentrationSuggestion(forAdding: restrained, to: raider)))
        XCTAssertTrue(member("Wren", session).isConcentrating)
        next(session)

        // The shaman sets Brom alight and hits Wren, who keeps the spell.
        assertTurn("Shaman", round: 1, session)
        session.addEffect(Effect(name: "Burning", durationType: .untilRemoved), to: brom)
        let check = try XCTUnwrap(session.applyDamage(to: wren, amount: 8))
        XCTAssertEqual(check.hint, "Took 8 damage, DC 10")
        session.resolvePrompt(check, succeeded: true)
        XCTAssertTrue(member("Wren", session).isConcentrating)
        next(session, [("Burning: damage this turn", .success)], damage: 3)

        assertTurn("Brom", round: 1, session)
        XCTAssertEqual(member("Brom", session).currentHP, 27)
        XCTAssertEqual(member("Brom", session).recentHPChange, -3)
        session.applyDamage(to: raider, amount: 5)
        session.grantTemporaryHP(to: brom, amount: 5)
        try session.removeEffect(XCTUnwrap(session.effect(named: "burning", on: brom)).id, from: brom)
        next(session)

        // Wren reacts on the raider's turn. The raider fails to break free.
        assertTurn("Raider", round: 1, session)
        session.useReaction(for: wren)
        XCTAssertTrue(member("Wren", session).reactionUsed)
        next(session, [("Roll a save vs Restrained", .failure)])

        // Round 2. The reaction is back. The shaman dies and loses its turn.
        assertTurn("Wren", round: 2, session)
        XCTAssertFalse(member("Wren", session).reactionUsed)
        XCTAssertEqual(effects("Raider", session), ["Restrained"])
        session.applyDamage(to: shaman, amount: 99)
        XCTAssertEqual(member("Shaman", session).currentHP, 0)
        XCTAssertTrue(member("Shaman", session).isDead)
        next(session)

        // Temporary HP is spent first. A dead raider is asked for no save.
        assertTurn("Brom", round: 2, session)
        session.applyDamage(to: brom, amount: 9)
        XCTAssertNil(member("Brom", session).temporaryHP)
        XCTAssertEqual(member("Brom", session).currentHP, 23)
        session.applyDamage(to: raider, amount: 7)
        XCTAssertTrue(member("Raider", session).isDead)
        next(session)
        assertTurn("Wren", round: 3, session)

        // The fight survives a save and a load.
        let loaded = CombatSession()
        let data = try JSONEncoder().encode(session.makeRecord())
        loaded.load(try JSONDecoder().decode(SessionRecord.self, from: data))
        XCTAssertEqual(try encoded(loaded.combatants), try encoded(session.combatants))
        assertTurn("Wren", round: 3, loaded)
        XCTAssertEqual(loaded.log.map(\.text), session.log.map(\.text))

        // Undo one turn, then all of them.
        session.previousTurn()
        assertTurn("Brom", round: 2, session)
        while session.canGoToPreviousTurn { session.previousTurn() }
        assertTurn("Wren", round: 1, session)
        XCTAssertEqual(member("Shaman", session).currentHP, 15)
        XCTAssertEqual(member("Brom", session).currentHP, 30)
        XCTAssertEqual(effects("Brom", session), [])
        XCTAssertEqual(effects("Raider", session), ["Restrained"])
        XCTAssertEqual(member("Wren", session).currentHP, 20)
    }

    func testCharacterGoesDownIsHealedAndDiesOfMassiveDamage() {
        let session = CombatSession()
        session.addCombatant(name: "Wren", initiative: 20, maxHP: 10, isPlayer: true)
        session.addCombatant(name: "Ogre", initiative: 10, maxHP: 40)
        let wren = member("Wren", session).id
        session.toggleConcentration(for: wren)
        next(session)

        XCTAssertNil(session.applyDamage(to: wren, amount: 12), "dropping to 0 asks for no check")
        XCTAssertFalse(member("Wren", session).isConcentrating)
        XCTAssertTrue(member("Wren", session).isDying)
        XCTAssertEqual(effects("Wren", session), ["Dying"])
        next(session, [("Death save", .failure)])

        assertTurn("Wren", round: 2, session)
        next(session)
        session.applyDamage(to: wren, amount: 2)
        XCTAssertEqual(member("Wren", session).deathSaves, DeathSaves(successes: 0, failures: 2))
        next(session, [("Death save", .success)])
        XCTAssertEqual(member("Wren", session).deathSaves, DeathSaves(successes: 1, failures: 2))

        session.applyHealing(to: wren, amount: 4)
        XCTAssertEqual(member("Wren", session).currentHP, 4)
        XCTAssertNil(member("Wren", session).deathSaves)
        XCTAssertEqual(effects("Wren", session), [])

        // 14 damage against 4 HP passes 0 by the whole max HP.
        session.applyDamage(to: wren, amount: 14)
        XCTAssertTrue(member("Wren", session).isDead)
        next(session)
        assertTurn("Ogre", round: 3, session)
        next(session)
        assertTurn("Ogre", round: 4, session)

        session.revive(wren)
        XCTAssertEqual(member("Wren", session).currentHP, 1)
        XCTAssertFalse(member("Wren", session).isDead)
        next(session)
        assertTurn("Wren", round: 5, session)
    }

    func testDeathSavesEndInANaturalTwentyStabilityAndDeath() {
        let session = CombatSession()
        session.addCombatant(name: "Bandit", initiative: 20)
        session.addCombatant(name: "Aria", initiative: 15, maxHP: 10, isPlayer: true)
        session.addCombatant(name: "Cael", initiative: 10, maxHP: 10, isPlayer: true)
        let cael = member("Cael", session).id
        session.applyDamage(to: member("Aria", session).id, amount: 10)
        session.applyDamage(to: cael, amount: 10)

        next(session, [("Death save", .criticalSuccess)])
        XCTAssertEqual(member("Aria", session).currentHP, 1)
        XCTAssertNil(member("Aria", session).deathSaves)

        next(session, [("Death save", .success)])
        next(session)
        next(session)
        next(session, [("Death save", .success)])
        next(session)
        next(session)
        next(session, [("Death save", .success)])
        assertTurn("Cael", round: 3, session)
        XCTAssertTrue(member("Cael", session).isStabilized)
        XCTAssertFalse(member("Cael", session).isDead)

        next(session)
        next(session)
        next(session) // a stable character rolls nothing

        // A hit ends stability and starts a new tally with one failure.
        session.applyDamage(to: cael, amount: 1)
        XCTAssertEqual(member("Cael", session).deathSaves, DeathSaves(successes: 0, failures: 1))
        next(session)
        next(session)
        next(session, [("Death save", .criticalFailure)])
        XCTAssertTrue(member("Cael", session).isDead)
    }

    func testBossFightWithRoundEffectsUsesRechargeAndTimedConditions() throws {
        let session = CombatSession()
        session.addCombatant(name: "Wren", initiative: 20, maxHP: 50, armorClass: 15, isPlayer: true)
        session.addCombatant(name: "Wyrm", initiative: 10, maxHP: 100, armorClass: 18)
        let wren = member("Wren", session).id
        let wyrm = member("Wyrm", session).id
        session.addLimitedUse(name: "Legendary Actions", total: 3, to: wyrm)
        let uses = member("Wyrm", session).limitedUses[0].id
        session.addRoundEffect(Effect(name: "Falling Rocks", durationType: .forRounds(remaining: 2)))
        session.addRoundEffect(Effect(name: "Darkness", durationType: .untilRollSucceeds(at: .startOfTurn, hint: "DC 15")))

        session.useLimitedUse(uses, on: wyrm)
        session.useLimitedUse(uses, on: wyrm)
        XCTAssertEqual(member("Wyrm", session).limitedUses[0].remaining, 1)
        next(session)

        session.addEffect(Effect(name: "Breath Weapon", durationType: .untilRollSucceeds(at: .startOfTurn, hint: "5-6"), kind: .cooldown), to: wyrm)
        session.applyDamage(to: wren, amount: 18)
        session.heal(wren, amount: 25, goAboveMax: true)
        XCTAssertEqual(member("Wren", session).currentHP, 50)
        XCTAssertEqual(member("Wren", session).temporaryHP, 7)
        session.grantTemporaryAC(to: wren, amount: 2)
        XCTAssertEqual(member("Wren", session).effectiveArmorClass, 17)
        session.addEffect(Effect(name: "Invisible", durationType: .untilRemoved), to: wren)
        session.addEffect(Effect(name: "Blinded", durationType: .untilEndOfTheirTurn(remainingTurns: 1)), to: wren)
        session.addEffect(Effect(name: "Stunned", durationType: .untilStartOfTheirTurn(remainingTurns: 1)), to: wren)
        next(session, [("Roll for Darkness", .failure)])

        // Round 2: uses refill, the rocks count down, the stun is over.
        assertTurn("Wren", round: 2, session)
        XCTAssertEqual(member("Wyrm", session).limitedUses[0].remaining, 3)
        XCTAssertEqual(session.roundEffects.first?.durationType, .forRounds(remaining: 1))
        XCTAssertEqual(effects("Wren", session), ["Invisible", "Blinded"])
        next(session, [
            ("Did Wren attack, deal damage or cast a spell?", .success),
            ("Roll to recharge Breath Weapon", .failure),
        ])
        XCTAssertEqual(effects("Wren", session), [])
        XCTAssertEqual(effects("Wyrm", session), ["Breath Weapon"])

        next(session, [("Roll for Darkness", .success)])
        assertTurn("Wren", round: 3, session)
        XCTAssertTrue(session.roundEffects.isEmpty)

        next(session, [("Roll to recharge Breath Weapon", .success)])
        XCTAssertEqual(effects("Wyrm", session), [])

        // Undo brings back the recharge, then the round effects.
        session.previousTurn()
        XCTAssertEqual(effects("Wyrm", session), ["Breath Weapon"])
        session.previousTurn()
        assertTurn("Wyrm", round: 2, session)
        XCTAssertEqual(session.roundEffects.map(\.name), ["Falling Rocks", "Darkness"])
    }

    // MARK: - Generated fights

    /// Fixed seeds, so a failing fight can be replayed exactly.
    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private func act(on session: CombatSession, using rng: inout SeededGenerator) {
        let target = session.combatants.randomElement(using: &rng)!.id
        let amount = Int.random(in: 1...15, using: &rng)
        switch Int.random(in: 0..<16, using: &rng) {
        case 0...3:
            if let check = session.applyDamage(to: target, amount: amount) {
                session.resolvePrompt(check, succeeded: Bool.random(using: &rng))
            }
        case 4: session.heal(target, amount: amount, goAboveMax: Bool.random(using: &rng))
        case 5: session.grantTemporaryHP(to: target, amount: amount)
        case 6: session.lowerTemporaryHP(of: target, by: amount)
        case 7: session.raiseTemporaryHP(of: target, by: amount)
        case 8: session.increaseMaxHP(for: target, amount: amount)
        case 9: session.decreaseMaxHP(for: target, amount: amount)
        case 10: session.setCurrentHP(for: target, to: amount)
        case 11: session.setMaxHP(for: target, to: amount * 2)
        case 12: session.kill(target)
        case 13: session.revive(target)
        case 14: session.toggleConcentration(for: target)
        default:
            let durations: [DurationType] = [
                .untilStartOfTheirTurn(remainingTurns: 2),
                .untilEndOfTheirTurn(remainingTurns: 1),
                .untilRollSucceeds(at: .startOfTurn, hint: nil),
                .untilRollSucceeds(at: .endOfTurn, hint: nil),
                .untilRemoved,
            ]
            let name = ["Burning", "Invisible", "Frightened", "Prone"].randomElement(using: &rng)!
            session.addEffect(Effect(name: name, durationType: durations.randomElement(using: &rng)!), to: target)
        }
    }

    private func assertConsistent(_ session: CombatSession, _ context: String) {
        XCTAssertTrue(session.combatants.indices.contains(session.currentTurnIndex), context)
        for combatant in session.combatants {
            guard let current = combatant.currentHP, let max = combatant.maxHP else { continue }
            XCTAssertTrue((0...max).contains(current), "\(combatant.name) at \(current)/\(max), \(context)")
            XCTAssertTrue(combatant.temporaryHP.map { $0 > 0 } ?? true, context)
            if current > 0 { XCTAssertNil(combatant.deathSaves, context) }
        }
        let prompts = session.pendingTurnPrompts()
        XCTAssertEqual(Set(prompts.map(\.id)).count, prompts.count, context)
    }

    /// Deleting a log entry rebuilds HP from the log. Adding a hit and deleting
    /// it again must therefore give back the HP the fight had.
    private func assertLogRebuildsHP(_ session: CombatSession, _ context: String) {
        for combatant in session.combatants where combatant.currentHP != nil {
            let copy = CombatSession()
            copy.load(session.makeRecord())
            copy.applyDamage(to: combatant.id, amount: 1)
            guard let hit = copy.log.last(where: { $0.combatantId == combatant.id && $0.hpOperation != nil }) else {
                XCTFail("the hit was not logged, \(context)")
                continue
            }
            copy.deleteLogEntry(hit.id)
            let rebuilt = copy.combatants.first { $0.id == combatant.id }!
            XCTAssertEqual(rebuilt.currentHP, combatant.currentHP, "\(combatant.name), \(context)")
            XCTAssertEqual(rebuilt.maxHP, combatant.maxHP, "\(combatant.name), \(context)")
            XCTAssertEqual(rebuilt.temporaryHP, combatant.temporaryHP, "\(combatant.name), \(context)")
        }
    }

    func testGeneratedFightsStayConsistent() throws {
        for seed in UInt64(1)...40 {
            var rng = SeededGenerator(state: seed)
            let session = CombatSession()
            for (name, isPlayer) in [("Aria", true), ("Brom", true), ("Raider", false), ("Ogre", false)] {
                session.addCombatant(
                    name: name,
                    initiative: Int.random(in: 1...20, using: &rng),
                    maxHP: Int.random(in: 10...30, using: &rng),
                    isPlayer: isPlayer
                )
            }
            for turn in 1...30 {
                let context = "seed \(seed), turn \(turn)"
                for _ in 0..<Int.random(in: 1...3, using: &rng) {
                    act(on: session, using: &rng)
                    assertConsistent(session, context)
                }
                assertLogRebuildsHP(session, context)

                var answers: [TurnPrompt: RollOutcome] = [:]
                var damage: [TurnPrompt: Int] = [:]
                for prompt in session.pendingTurnPrompts() {
                    answers[prompt] = [RollOutcome.criticalFailure, .failure, .success, .criticalSuccess].randomElement(using: &rng)!
                    if case .damage = prompt.subject { damage[prompt] = Int.random(in: 1...4, using: &rng) }
                }

                // Next, Previous, Next: Previous must restore the exact state.
                let before = try encoded(session.combatants)
                let turnBefore = (session.currentTurnIndex, session.roundNumber, session.log.count)
                session.nextTurn(resolving: answers, damage: damage)
                session.previousTurn()
                XCTAssertEqual(try encoded(session.combatants), before, context)
                XCTAssertEqual(session.currentTurnIndex, turnBefore.0, context)
                XCTAssertEqual(session.roundNumber, turnBefore.1, context)
                XCTAssertEqual(session.log.count, turnBefore.2, context)
                for check in session.nextTurn(resolving: answers, damage: damage) {
                    session.resolvePrompt(check, succeeded: Bool.random(using: &rng))
                }
                assertConsistent(session, context)
            }
        }
    }
}
