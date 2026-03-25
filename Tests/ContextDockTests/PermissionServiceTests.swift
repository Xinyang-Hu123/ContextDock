import XCTest
@testable import ContextDock

final class PermissionServiceTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "PermissionServiceTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        if let suiteName {
            defaults.removePersistentDomain(forName: suiteName)
        }
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    @MainActor
    func testStateIsNotDeterminedBeforePrompt() {
        let service = AccessibilityPermissionService(
            authorizer: FakeAccessibilityAuthorizer(isTrustedValue: false, requestResult: false),
            userDefaults: defaults
        )

        XCTAssertEqual(service.refreshAccessibilityState(), .notDetermined)
    }

    @MainActor
    func testStateBecomesDeniedAfterPromptAndStillNotTrusted() {
        let service = AccessibilityPermissionService(
            authorizer: FakeAccessibilityAuthorizer(isTrustedValue: false, requestResult: false),
            userDefaults: defaults
        )

        XCTAssertEqual(service.requestAccessibilityPermission(), .denied)
    }

    @MainActor
    func testStateIsGrantedWhenTrusted() {
        let service = AccessibilityPermissionService(
            authorizer: FakeAccessibilityAuthorizer(isTrustedValue: true, requestResult: true),
            userDefaults: defaults
        )

        XCTAssertEqual(service.refreshAccessibilityState(), .granted)
    }
}

private struct FakeAccessibilityAuthorizer: AccessibilityAuthorizing {
    let isTrustedValue: Bool
    let requestResult: Bool

    func isProcessTrusted() -> Bool {
        isTrustedValue
    }

    func requestTrustPrompt() -> Bool {
        requestResult
    }
}
