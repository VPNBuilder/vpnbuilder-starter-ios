import XCTest

final class AppVersionTests: XCTestCase {
    func testNumericComparison() {
        XCTAssertTrue(AppVersion.isOlder("1.9.2", than: "1.10.0"))
        XCTAssertFalse(AppVersion.isOlder("1.10.0", than: "1.9.2"))
        XCTAssertTrue(AppVersion.isOlder("0.1.0", than: "0.2"))
        XCTAssertTrue(AppVersion.isOlder("2", than: "2.0.1"))
    }

    func testEqualWithMissingParts() {
        XCTAssertEqual(AppVersion.compare("1.2", "1.2.0"), .orderedSame)
        XCTAssertEqual(AppVersion.compare("v1.2.0", "1.2"), .orderedSame)
        XCTAssertFalse(AppVersion.isOlder("1.2", than: "1.2.0"))
    }

    func testIgnoresPreReleaseAndBuildMetadata() {
        XCTAssertEqual(AppVersion.compare("1.2.3-beta.1", "1.2.3"), .orderedSame)
        XCTAssertEqual(AppVersion.compare("1.2.3+45", "1.2.3"), .orderedSame)
        XCTAssertEqual(AppVersion.compare("1.2.3 (45)", "1.2.3"), .orderedSame)
    }

    func testRequiresUpdate() {
        XCTAssertTrue(AppVersion.requiresUpdate(current: "0.1.0", minSupported: "0.2.0"))
        XCTAssertFalse(AppVersion.requiresUpdate(current: "0.2.0", minSupported: "0.2.0"))
        XCTAssertFalse(AppVersion.requiresUpdate(current: "1.0", minSupported: nil))
        XCTAssertFalse(AppVersion.requiresUpdate(current: "1.0", minSupported: " "))
    }
}
