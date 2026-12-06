import Foundation
import WireGuardKit

/// Parses the wg-quick text from `TunnelPayload` into WireGuardKit's
/// `TunnelConfiguration`, with the private key supplied separately (it comes
/// from the shared Keychain, not from the VPN configuration).
///
/// Supports [Interface] Address, DNS, ListenPort, MTU and [Peer] PublicKey,
/// PresharedKey, Endpoint, AllowedIPs, PersistentKeepalive.
enum WireGuardConfigParser {
    enum ParseError: Error, Equatable, LocalizedError {
        case missingInterface
        case noPeers
        case invalidPrivateKey
        case invalid(key: String, value: String)

        var errorDescription: String? {
            switch self {
            case .missingInterface: return "The WireGuard config has no [Interface] section."
            case .noPeers: return "The WireGuard config has no [Peer] section."
            case .invalidPrivateKey: return "The stored WireGuard private key is invalid."
            case let .invalid(key, value): return "Invalid WireGuard setting \(key): \(value)"
            }
        }
    }

    static func parse(_ text: String, privateKey: String, name: String? = nil) throws -> TunnelConfiguration {
        var section = ""
        var interfaceFields: [String: [String]] = [:]
        var peers: [[String: [String]]] = []
        var sawInterface = false

        for raw in text.components(separatedBy: .newlines) {
            var line = raw
            if let comment = line.firstIndex(where: { $0 == "#" || $0 == ";" }) { line = String(line[..<comment]) }
            line = line.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("[") && line.hasSuffix("]") {
                section = line.dropFirst().dropLast().trimmingCharacters(in: .whitespaces).lowercased()
                switch section {
                case "interface": sawInterface = true
                case "peer": peers.append([:])
                default: throw ParseError.invalid(key: "section", value: section)
                }
                continue
            }
            guard let eq = line.firstIndex(of: "=") else { throw ParseError.invalid(key: "line", value: line) }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            switch section {
            case "interface": interfaceFields[key, default: []].append(value)
            case "peer": peers[peers.count - 1][key, default: []].append(value)
            default: throw ParseError.invalid(key: "line", value: line)
            }
        }

        guard sawInterface else { throw ParseError.missingInterface }
        guard let key = PrivateKey(base64Key: privateKey) else { throw ParseError.invalidPrivateKey }

        var interface = InterfaceConfiguration(privateKey: key)
        interface.addresses = try list(interfaceFields["address"]).map { value in
            guard let range = IPAddressRange(from: value) else { throw ParseError.invalid(key: "Address", value: value) }
            return range
        }
        for entry in list(interfaceFields["dns"]) {
            if let server = DNSServer(from: entry) {
                interface.dns.append(server)
            } else {
                interface.dnsSearch.append(entry)
            }
        }
        if let value = interfaceFields["listenport"]?.last {
            guard let port = UInt16(value) else { throw ParseError.invalid(key: "ListenPort", value: value) }
            interface.listenPort = port
        }
        if let value = interfaceFields["mtu"]?.last {
            guard let mtu = UInt16(value) else { throw ParseError.invalid(key: "MTU", value: value) }
            interface.mtu = mtu
        }

        guard !peers.isEmpty else { throw ParseError.noPeers }
        let peerConfigurations: [PeerConfiguration] = try peers.map { fields in
            guard let value = fields["publickey"]?.last, let publicKey = PublicKey(base64Key: value) else {
                throw ParseError.invalid(key: "PublicKey", value: fields["publickey"]?.last ?? "(missing)")
            }
            var peer = PeerConfiguration(publicKey: publicKey)
            if let value = fields["presharedkey"]?.last {
                guard let psk = PreSharedKey(base64Key: value) else {
                    throw ParseError.invalid(key: "PresharedKey", value: "(redacted)")
                }
                peer.preSharedKey = psk
            }
            if let value = fields["endpoint"]?.last {
                guard let endpoint = Endpoint(from: value) else { throw ParseError.invalid(key: "Endpoint", value: value) }
                peer.endpoint = endpoint
            }
            peer.allowedIPs = try list(fields["allowedips"]).map { value in
                guard let range = IPAddressRange(from: value) else { throw ParseError.invalid(key: "AllowedIPs", value: value) }
                return range
            }
            if let value = fields["persistentkeepalive"]?.last, value.lowercased() != "off" {
                guard let seconds = UInt16(value) else { throw ParseError.invalid(key: "PersistentKeepalive", value: value) }
                peer.persistentKeepAlive = seconds == 0 ? nil : seconds
            }
            return peer
        }
        return TunnelConfiguration(name: name, interface: interface, peers: peerConfigurations)
    }

    /// Comma-separated values across repeated lines, trimmed.
    private static func list(_ values: [String]?) -> [String] {
        (values ?? []).flatMap { $0.split(separator: ",") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
