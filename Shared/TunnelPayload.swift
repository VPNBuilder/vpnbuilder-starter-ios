import Foundation

/// What the app hands the Packet Tunnel extension, inside
/// `NETunnelProviderProtocol.providerConfiguration`.
///
/// It holds the wg-quick config **without** the `PrivateKey` line (the
/// extension reads the key from the shared Keychain) and never the account
/// token: the extension doesn't call the VPNBuilder API.
struct TunnelPayload: Codable, Equatable, Sendable {
    static let providerConfigurationKey = "starter.payload"

    /// `[Interface]` + `[Peer]` without `PrivateKey`.
    var wgQuickConfig: String
    /// For logs and the VPN's description, e.g. "London, United Kingdom".
    var serverName: String
    var serverId: Int

    enum PayloadError: Error, LocalizedError {
        case missing
        case containsPrivateKey
        var errorDescription: String? {
            switch self {
            case .missing: return "The VPN configuration has no tunnel settings. Connect again from the app."
            case .containsPrivateKey: return "Refusing to store a private key in the VPN configuration."
            }
        }
    }

    /// The dictionary for `providerConfiguration`.
    func providerConfiguration() throws -> [String: Any] {
        guard !WgQuickText.containsPrivateKey(wgQuickConfig) else { throw PayloadError.containsPrivateKey }
        return [Self.providerConfigurationKey: try JSONEncoder().encode(self)]
    }

    init(wgQuickConfig: String, serverName: String, serverId: Int) {
        self.wgQuickConfig = wgQuickConfig
        self.serverName = serverName
        self.serverId = serverId
    }

    init(providerConfiguration: [String: Any]?) throws {
        guard let data = providerConfiguration?[Self.providerConfigurationKey] as? Data else {
            throw PayloadError.missing
        }
        self = try JSONDecoder().decode(TunnelPayload.self, from: data)
    }
}

/// Small helpers for wg-quick text.
enum WgQuickText {
    private static func isPrivateKeyLine(_ line: Substring) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let eq = trimmed.firstIndex(of: "=") else { return false }
        return trimmed[..<eq].trimmingCharacters(in: .whitespaces).lowercased() == "privatekey"
    }

    /// The config with every `PrivateKey = …` line removed.
    static func removingPrivateKey(from config: String) -> String {
        config.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !isPrivateKeyLine($0) }
            .joined(separator: "\n")
    }

    static func containsPrivateKey(_ config: String) -> Bool {
        config.split(separator: "\n").contains(where: isPrivateKeyLine)
    }
}
