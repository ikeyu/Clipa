import XCTest
@testable import Clipa

final class ExclusionGuardTests: XCTestCase {
    func test_allowsNormalBundleID() {
        let guard_ = ExclusionGuard(
            secureInputProvider: { false },
            frontmostBundleIDProvider: { "com.apple.Safari" },
            excludedBundleIDs: ["com.agilebits.onepassword7"],
            userExcludedBundleIDsProvider: { [] }
        )
        XCTAssertTrue(guard_.shouldCapture())
    }

    func test_blocksExcludedBundleID() {
        let guard_ = ExclusionGuard(
            secureInputProvider: { false },
            frontmostBundleIDProvider: { "com.agilebits.onepassword7" },
            excludedBundleIDs: ["com.agilebits.onepassword7"],
            userExcludedBundleIDsProvider: { [] }
        )
        XCTAssertFalse(guard_.shouldCapture())
    }

    func test_blocksWhenSecureInput() {
        let guard_ = ExclusionGuard(
            secureInputProvider: { true },
            frontmostBundleIDProvider: { "com.apple.Terminal" },
            excludedBundleIDs: [],
            userExcludedBundleIDsProvider: { [] }
        )
        XCTAssertFalse(guard_.shouldCapture())
    }

    func test_allowsWhenFrontmostIsNil() {
        let guard_ = ExclusionGuard(
            secureInputProvider: { false },
            frontmostBundleIDProvider: { nil },
            excludedBundleIDs: ["com.agilebits.onepassword7"],
            userExcludedBundleIDsProvider: { [] }
        )
        XCTAssertTrue(guard_.shouldCapture())
    }
}
