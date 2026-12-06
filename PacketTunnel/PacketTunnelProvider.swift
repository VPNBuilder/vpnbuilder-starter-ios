import NetworkExtension
import WireGuardKit

/// The Packet Tunnel extension: runs WireGuard (WireGuardKit) for the app.
///
/// It reads the wg-quick config from `providerConfiguration` and the private
/// key from the shared Keychain. It has no account token and never calls the
/// VPNBuilder API; the app fetches everything before starting the tunnel.
final class PacketTunnelProvider: NEPacketTunnelProvider {
    private let log = AppLog.shared

    private lazy var adapter: WireGuardAdapter = {
        WireGuardAdapter(with: self) { [log] level, message in
            log.log(message, level == .error ? .error : .debug)
        }
    }()

    enum TunnelError: Error, LocalizedError, CustomNSError {
        case noProtocolConfiguration
        case missingPrivateKey
        case adapter(String)

        static var errorDomain: String { "StarterVPN.PacketTunnel" }
        var errorCode: Int {
            switch self {
            case .noProtocolConfiguration: return 1
            case .missingPrivateKey: return 2
            case .adapter: return 3
            }
        }
        var errorDescription: String? {
            switch self {
            case .noProtocolConfiguration: return "The VPN configuration is missing. Connect again from the app."
            case .missingPrivateKey: return "This device's WireGuard key is missing. Connect again from the app."
            case .adapter(let message): return message
            }
        }
        var errorUserInfo: [String: Any] { [NSLocalizedDescriptionKey: errorDescription ?? ""] }
    }

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        log.log("Starting tunnel")
        let configuration: TunnelConfiguration
        do {
            guard let proto = protocolConfiguration as? NETunnelProviderProtocol else {
                throw TunnelError.noProtocolConfiguration
            }
            let payload = try TunnelPayload(providerConfiguration: proto.providerConfiguration)
            guard let privateKey = WireGuardKeyStore().load() else { throw TunnelError.missingPrivateKey }
            configuration = try WireGuardConfigParser.parse(payload.wgQuickConfig, privateKey: privateKey, name: payload.serverName)
            log.log("Connecting to \(payload.serverName) (server \(payload.serverId))")
        } catch {
            log.log("Start failed: \(error.localizedDescription)", .error)
            completionHandler(error)
            return
        }

        adapter.start(tunnelConfiguration: configuration) { [log] error in
            if let error {
                let message = Self.describe(error)
                log.log("WireGuard failed to start: \(message)", .error)
                completionHandler(TunnelError.adapter(message))
            } else {
                log.log("Tunnel started")
                completionHandler(nil)
            }
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        log.log("Stopping tunnel (reason \(reason.rawValue))")
        adapter.stop { [log] error in
            if let error { log.log("WireGuard stop error: \(Self.describe(error))", .error) }
            completionHandler()
        }
    }

    override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)? = nil) {
        // Reply with WireGuard's runtime config (UAPI text: transfer counters,
        // last handshake) if the app asks. Contains no private key: the app
        // scrubs it anyway before logging.
        adapter.getRuntimeConfiguration { completionHandler?($0.map { Data($0.utf8) }) }
    }

    private static func describe(_ error: WireGuardAdapterError) -> String {
        switch error {
        case .cannotLocateTunnelFileDescriptor: return "Cannot locate the tunnel file descriptor."
        case .invalidState: return "The WireGuard adapter is in an invalid state."
        case .dnsResolution(let failures):
            return "Could not resolve \(failures.map(\.address).joined(separator: ", "))."
        case .setNetworkSettings(let error): return "Could not apply network settings: \(error.localizedDescription)"
        case .startWireGuardBackend(let code): return "The WireGuard backend failed to start (\(code))."
        }
    }
}
