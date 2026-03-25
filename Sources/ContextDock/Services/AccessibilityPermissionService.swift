import ApplicationServices
import Foundation

private enum PermissionKeys {
    static let didPromptAccessibility = "permission.didPromptAccessibility"
}

protocol AccessibilityAuthorizing {
    func isProcessTrusted() -> Bool
    func requestTrustPrompt() -> Bool
}

struct SystemAccessibilityAuthorizer: AccessibilityAuthorizing {
    func isProcessTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    func requestTrustPrompt() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}

@MainActor
final class AccessibilityPermissionService: PermissionService {
    private let authorizer: AccessibilityAuthorizing
    private let userDefaults: UserDefaults

    init(authorizer: AccessibilityAuthorizing = SystemAccessibilityAuthorizer(), userDefaults: UserDefaults = .standard) {
        self.authorizer = authorizer
        self.userDefaults = userDefaults
    }

    var accessibilityState: AccessibilityAuthorizationState {
        refreshAccessibilityState()
    }

    @discardableResult
    func refreshAccessibilityState() -> AccessibilityAuthorizationState {
        if authorizer.isProcessTrusted() {
            return .granted
        }

        if userDefaults.bool(forKey: PermissionKeys.didPromptAccessibility) {
            return .denied
        }
        return .notDetermined
    }

    @discardableResult
    func requestAccessibilityPermission() -> AccessibilityAuthorizationState {
        userDefaults.set(true, forKey: PermissionKeys.didPromptAccessibility)
        _ = authorizer.requestTrustPrompt()
        return refreshAccessibilityState()
    }
}
