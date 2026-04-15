import Foundation
import AppKit
import Carbon.HIToolbox

struct ExclusionGuard {
    var secureInputProvider: () -> Bool
    var frontmostBundleIDProvider: () -> String?
    var excludedBundleIDs: Set<String>

    static let defaultExcludedBundleIDs: Set<String> = [
        "com.agilebits.onepassword7",
        "com.agilebits.onepassword-osx",
        "com.bitwarden.desktop",
        "com.apple.keychainaccess",
        "com.lastpass.LastPass"
    ]

    init(
        secureInputProvider: @escaping () -> Bool = { IsSecureEventInputEnabled() },
        frontmostBundleIDProvider: @escaping () -> String? = {
            NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        },
        excludedBundleIDs: Set<String> = ExclusionGuard.defaultExcludedBundleIDs
    ) {
        self.secureInputProvider = secureInputProvider
        self.frontmostBundleIDProvider = frontmostBundleIDProvider
        self.excludedBundleIDs = excludedBundleIDs
    }

    func shouldCapture() -> Bool {
        if secureInputProvider() { return false }
        guard let id = frontmostBundleIDProvider() else { return true }
        return !excludedBundleIDs.contains(id)
    }
}
