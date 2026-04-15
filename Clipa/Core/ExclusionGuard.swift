import Foundation
import AppKit
import Carbon.HIToolbox

struct ExclusionGuard {
    static let userDefaultsKey = "ClipaUserExcludedBundleIDs"

    var secureInputProvider: () -> Bool
    var frontmostBundleIDProvider: () -> String?
    var excludedBundleIDs: Set<String>
    var userExcludedBundleIDsProvider: () -> Set<String>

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
        excludedBundleIDs: Set<String> = ExclusionGuard.defaultExcludedBundleIDs,
        userExcludedBundleIDsProvider: @escaping () -> Set<String> = {
            Set(UserDefaults.standard.stringArray(forKey: ExclusionGuard.userDefaultsKey) ?? [])
        }
    ) {
        self.secureInputProvider = secureInputProvider
        self.frontmostBundleIDProvider = frontmostBundleIDProvider
        self.excludedBundleIDs = excludedBundleIDs
        self.userExcludedBundleIDsProvider = userExcludedBundleIDsProvider
    }

    func shouldCapture() -> Bool {
        if secureInputProvider() { return false }
        guard let id = frontmostBundleIDProvider() else { return true }
        let combined = excludedBundleIDs.union(userExcludedBundleIDsProvider())
        return !combined.contains(id)
    }
}

@MainActor
final class ExclusionListStore {
    static let shared = ExclusionListStore()
    private init() {}

    var userExcluded: [String] {
        UserDefaults.standard.stringArray(forKey: ExclusionGuard.userDefaultsKey) ?? []
    }

    func add(_ bundleID: String) {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var arr = userExcluded
        if !arr.contains(trimmed) {
            arr.append(trimmed)
            UserDefaults.standard.set(arr, forKey: ExclusionGuard.userDefaultsKey)
        }
    }

    func remove(_ bundleID: String) {
        var arr = userExcluded
        arr.removeAll { $0 == bundleID }
        UserDefaults.standard.set(arr, forKey: ExclusionGuard.userDefaultsKey)
    }
}
