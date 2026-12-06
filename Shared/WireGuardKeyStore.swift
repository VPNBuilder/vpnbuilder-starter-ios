import Foundation
import Security

/// The device's WireGuard private key, stored in the Keychain under the App
/// Group's access group so the Packet Tunnel extension can read it.
///
/// The key never leaves the device and is never written into the VPN
/// configuration (`providerConfiguration`). The account token is *not* here:
/// it stays in the app's private Keychain items (`KeychainTokenStore`).
struct WireGuardKeyStore: Sendable {
    /// Keychain access group. On iOS an App Group id works as an access group
    /// with no extra entitlement. `nil` uses the target's default group.
    let accessGroup: String?
    let service: String
    let account: String

    init(accessGroup: String? = SharedConfig.appGroup,
         service: String = "org.vpnbuilder.starter.wireguard",
         account: String = "private-key") {
        self.accessGroup = (accessGroup?.isEmpty ?? true) ? nil : accessGroup
        self.service = service
        self.account = account
    }

    enum KeychainError: Error, LocalizedError {
        case status(OSStatus)
        var errorDescription: String? {
            switch self {
            case .status(let status):
                let text = SecCopyErrorMessageString(status, nil) as String? ?? "unknown"
                return "Keychain error \(status): \(text)"
            }
        }
    }

    private func baseQuery() -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if let accessGroup { query[kSecAttrAccessGroup as String] = accessGroup }
        #if os(macOS)
        query[kSecUseDataProtectionKeychain as String] = true
        #endif
        return query
    }

    /// The stored base64 private key, if any.
    func load() -> String? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Saves (or replaces) the private key. Readable after the first unlock so
    /// the tunnel can start (or restart) while the device is locked.
    func save(_ privateKey: String) throws {
        delete()
        var query = baseQuery()
        query[kSecValueData as String] = Data(privateKey.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError.status(status) }
    }

    func delete() {
        SecItemDelete(baseQuery() as CFDictionary)
    }
}
