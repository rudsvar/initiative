import SwiftUI

/// Damage or heal in one step, straight from the roster: tap a combatant's heart
/// and this opens with the amount selected and the keyboard up. Type a number, then
/// − for damage or + for heal. Deliberately nothing else on it: the Health card on
/// the detail screen does the rest.
struct QuickHPSheet: View {
    let session: CombatSession
    let combatantId: UUID
    /// Hands a concentration check raised by the damage back to the roster.
    let onDamage: (TurnPrompt?) -> Void
    let close: () -> Void

    /// The sheet's height: the buttons, the drag indicator above and a margin
    /// below. Scales with the text size. The shared self-sizing sheet is not used:
    /// it measured this one far too tall.
    @ScaledMetric(relativeTo: .title2) private var sheetHeight = 96

    @State private var amount = "1"
    @State private var pendingHeal: Int?

    private var combatant: Combatant? { session.combatants.first { $0.id == combatantId } }

    var body: some View {
        if let current = combatant?.currentHP, let max = combatant?.maxHP {
            HStack(spacing: Theme.Spacing.lg) {
                ControlButton(systemImage: "minus", tint: Theme.statusBad, label: "Damage") {
                    onDamage(session.applyDamage(to: combatantId, amount: AmountControlLine.amount(from: amount)))
                    close()
                }
                SelectAllTextField(
                    text: $amount,
                    placeholder: "1",
                    font: .preferredFont(forTextStyle: .title2).semibold,
                    keyboardType: .numberPad,
                    focusOnAppear: true
                )
                .frame(width: 88, height: 48)
                .background(Theme.surfaceRaised)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
                .accessibilityLabel("Amount")
                ControlButton(systemImage: "plus", tint: Theme.statusGood, label: "Heal") {
                    let amount = AmountControlLine.amount(from: amount)
                    if CombatSession.healOverflow(current: current, max: max, amount: amount) > 0 {
                        pendingHeal = amount
                    } else {
                        session.heal(combatantId, amount: amount, goAboveMax: false)
                        close()
                    }
                }
            }
            .padding(.top, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .presentationDetents([.height(sheetHeight)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.regularMaterial)
            .healPastMaxDialog($pendingHeal, session: session, combatantId: combatantId, current: current, max: max, onChosen: close)
        }
    }
}
