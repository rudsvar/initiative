/// The version line shown at the bottom of the main menu, read from the app's own
/// Info.plist so it never has to be edited by hand. The build number is what
/// tells two beta builds of the same version apart.
enum AppVersion {
    static func label(info: [String: Any]?) -> String? {
        guard let version = info?["CFBundleShortVersionString"] as? String else { return nil }
        guard let build = info?["CFBundleVersion"] as? String else { return "Version \(version)" }
        return "Version \(version) (\(build))"
    }
}
