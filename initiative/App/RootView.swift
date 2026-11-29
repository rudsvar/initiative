import SwiftUI

enum Route: Hashable {
    case combat
    case sessionList
    case characterList
    case creatureList
    case encounterList
    case newSessionChooser
    case appearance
    case combatantDetail(UUID)
    #if DEBUG
    case scenarios
    /// The combat screen opened from Test Scenarios: its back button returns there.
    case scenarioCombat
    #endif
}

/// App-wide navigation root. Owns the single CombatSession, SessionStore,
/// PresetStore, and EncounterStore instances and the navigation path shared
/// across screens.
struct RootView: View {
    init() {
        Theme.applyNavigationBarAppearance()
    }

    #if DEBUG
    /// The value after `name` on the command line, if the app was launched with it.
    private static func argument(_ name: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: name), args.indices.contains(i + 1) else { return nil }
        return args[i + 1]
    }

    /// The scenario named after `-scenario`.
    private static var scenarioArgument: String? { argument("-scenario") }

    /// Set while the store screenshots are taken: `fight` opens their combat,
    /// `menu` starts at the main menu. Either leaves the test characters out.
    private static var screenshotArgument: String? { argument("-screenshot") }
    #endif

    @State private var themeController = ThemeController.shared
    @State private var session = CombatSession()
    @State private var sessionStore = SessionStore()
    @State private var presetStore = PresetStore()
    @State private var encounterStore = EncounterStore()
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            MainMenuView(
                session: session,
                sessionStore: sessionStore,
                presetStore: presetStore,
                path: $path
            )
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .combat:
                    ContentView(session: session, sessionStore: sessionStore, presetStore: presetStore, path: $path)
                case .sessionList:
                    SessionListView(session: session, sessionStore: sessionStore, path: $path)
                case .characterList:
                    PresetListView(presetStore: presetStore, characters: true)
                case .creatureList:
                    PresetListView(presetStore: presetStore, characters: false)
                case .encounterList:
                    EncounterListView(encounterStore: encounterStore, presetStore: presetStore)
                case .newSessionChooser:
                    NewSessionView(session: session, encounterStore: encounterStore, path: $path)
                case .appearance:
                    AppearanceView(controller: themeController)
                #if DEBUG
                case .scenarios:
                    DebugScenariosView(session: session, path: $path)
                case .scenarioCombat:
                    ContentView(session: session, sessionStore: sessionStore, presetStore: presetStore, path: $path, backReturnsToPreviousScreen: true)
                #endif
                case .combatantDetail(let combatantId):
                    CombatantDetailView(session: session, combatantId: combatantId)
                }
            }
        }
        // Runs on every launch, not just the first: built-in creatures and
        // encounters are permanent fixtures, so anything missing — new in this
        // version, or renamed away by the user — is put back.
        .onAppear {
            #if DEBUG
            // Debug builds only: `-scenario <name>` opens that test-only combat at launch.
            if session.combatants.isEmpty, let name = Self.scenarioArgument, let make = TestCombats.scenarios[name] {
                session.load(make().makeRecord())
                path.append(Route.combat)
            }
            if session.combatants.isEmpty, Self.screenshotArgument == "fight" {
                session.load(ScreenshotFight.make().makeRecord())
                // For the layout tests, which try other names.
                if let name = ProcessInfo.processInfo.environment["SCREENSHOT_NAME"] { session.name = name }
                path.append(Route.combat)
            }
            #endif
            // One-time clean-up before the creature list is rebuilt: the owner's
            // own creatures and characters are removed, so the new built-in set
            // starts clean. Approved by the owner on 2026-11-17, before release.
            // The key is what makes it run once per install: never rename or
            // reuse it, or it runs again over data people have made since.
            presetStore.removeUserCreatures(once: "removedUserCreaturesV2")
            presetStore.installDefaults()
            #if DEBUG
            if Self.screenshotArgument == nil {
                presetStore.installTestCharacters()
            }
            #endif
            encounterStore.installDefaults()
        }
        // Forcing the selected palette's appearance makes every system-provided
        // color (Form/List default backgrounds, .primary/.secondary text,
        // placeholder text, native toolbar chrome, the keyboard) follow it
        // automatically instead of clashing whenever the device's own setting
        // disagrees — which is why the palette declares an appearance rather than
        // the app hardcoding .dark: Parchment is light, and everything system-drawn
        // has to know that. Screens still set Theme.background explicitly where
        // they want the palette's exact tint rather than the system's neutral
        // gray (see ContentView for the pattern).
        .preferredColorScheme(Theme.colorScheme)
        .tint(Theme.accent)
    }
}

#Preview {
    RootView()
}
