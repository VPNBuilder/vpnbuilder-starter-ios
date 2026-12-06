import Foundation
import VPNBuilder

/// Turns a VPNBuilder profile into what the tunnel extension needs.
enum TunnelConfigBuilder {
    enum BuildError: Error, Equatable, LocalizedError {
        /// The profile has no `wireguard` block (the server doesn't offer it).
        case wireGuardUnavailable
        /// `wireguard.address` is nil: the key isn't registered for this device.
        case keyNotRegistered

        var errorDescription: String? {
            switch self {
            case .wireGuardUnavailable: return "This server doesn't offer WireGuard. Pick another server."
            case .keyNotRegistered: return "This device's WireGuard key isn't registered yet. Try connecting again."
            }
        }
    }

    /// The payload for `providerConfiguration`: the wg-quick config built by
    /// the SDK, minus the private key (the extension reads that from the
    /// shared Keychain).
    static func payload(profile: VpnProfile, server: Server, privateKey: String) throws -> TunnelPayload {
        guard let wireguard = profile.wireguard else { throw BuildError.wireGuardUnavailable }
        guard let full = wireguard.wireGuardConfig(privateKey: privateKey) else { throw BuildError.keyNotRegistered }
        return TunnelPayload(
            wgQuickConfig: WgQuickText.removingPrivateKey(from: full),
            serverName: ServerList.title(server),
            serverId: server.id
        )
    }

    /// The host part of `wireguard.endpoint` ("203.0.113.20:51820" → "203.0.113.20",
    /// "[2001:db8::1]:51820" → "2001:db8::1"), shown as the VPN's server in Settings.
    static func endpointHost(_ endpoint: String) -> String {
        if endpoint.hasPrefix("["), let close = endpoint.firstIndex(of: "]") {
            return String(endpoint[endpoint.index(after: endpoint.startIndex)..<close])
        }
        if let colon = endpoint.lastIndex(of: ":"), endpoint.filter({ $0 == ":" }).count == 1 {
            return String(endpoint[..<colon])
        }
        return endpoint
    }
}
