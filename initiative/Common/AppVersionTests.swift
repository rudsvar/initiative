import XCTest
@testable import initiative

final class AppVersionTests: XCTestCase {

    func testShowsTheVersionAndTheBuildNumber() {
        XCTAssertEqual(
            AppVersion.label(info: ["CFBundleShortVersionString": "1.0.1", "CFBundleVersion": "23"]),
            "Version 1.0.1 (23)"
        )
    }

    func testLeavesOutAMissingBuildNumber() {
        XCTAssertEqual(AppVersion.label(info: ["CFBundleShortVersionString": "1.0.1"]), "Version 1.0.1")
    }

    func testShowsNothingWithoutAVersion() {
        XCTAssertNil(AppVersion.label(info: ["CFBundleVersion": "23"]))
        XCTAssertNil(AppVersion.label(info: nil))
    }

    /// The real app must have both, or the main menu would show half a line.
    func testTheAppBundleHasBoth() throws {
        let label = try XCTUnwrap(AppVersion.label(info: Bundle.main.infoDictionary))
        XCTAssertNotNil(label.range(of: #"^Version \d+\.\d+\.\d+ \(\d+\)$"#, options: .regularExpression), label)
    }
}
