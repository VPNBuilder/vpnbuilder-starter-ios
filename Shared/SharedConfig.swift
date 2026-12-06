import Foundation

/// Settings both the app and the tunnel extension read from their own
/// Info.plist. The values come from Config/Brand.xcconfig.
enum SharedConfig {
    /// The App Group shared by the app and the extension. Also used as the
    /// Keychain access group for the WireGuard private key.
    static var appGroup: String {
        let value = Bundle.main.object(forInfoDictionaryKey: "BrandAppGroup") as? String ?? ""
        return value.trimmingCharacters(in: .whitespaces)
    }

    /// The App Group's shared folder, or `nil` when the App Group entitlement
    /// is missing (for example an unsigned simulator build).
    static var sharedContainerURL: URL? {
        guard !appGroup.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }
}
