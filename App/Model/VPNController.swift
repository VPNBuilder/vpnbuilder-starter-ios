import Foundation
@preconcurrency import NetworkExtension
import VPNBuilder

/// Owns the app's VPN configuration (`NETunnelProviderManager`) and drives
/// the connect flow:
///
/// 1. Register this install's WireGuard key once (`registerWireGuardKey()`),
///    keeping the private key in the shared Keychain.
/// 2. Fetch the server's profile (`getVpnProfile(serverId:)`).
/// 3. Save the VPN configuration with the wg-quick config (no private key,
///    no account token) in `providerConfiguration`.
/// 4. Start the tunnel. `NEVPNStatus` notifications drive the UI.
@MainActor
final class VPNController: ObservableObject {
    @Published private(set) var status: NEVPNStatus = .invalid
    /// True while preparing a connection (API calls, saving the configuration),
    /// before iOS reports `.connecting`.
    @Published private(set) var isPreparing = false
    /// The reason the last connection attempt ended, from the extension.
    @Published var disconnectError: String?
    @Published private(set) var connectedDate: Date?

    private let client: VPNBuilderClient
    private let keyStore = WireGuardKeyStore()
    private let log = AppLog.shared
    private var manager: NETunnelProviderManager?
    private var previousStatus: NEVPNStatus = .invalid

    /// Set once the current key is registered with the API for this install.
    /// UserDefaults is wiped on reinstall but the Keychain isn't, so after a
    /// reinstall the existing key is registered again.
    private var keyRegistered: Bool {
        get { UserDefaults.standard.bool(forKey: "wireguardKeyRegistered") }
        set { UserDefaults.standard.set(newValue, forKey: "wireguardKeyRegistered") }
    }

    init(client: VPNBuilderClient) {
        self.client = client
        // The controller lives as long as the app, so the observer is never removed.
        _ = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.statusChanged() }
        }
    }

    var isConnectedOrConnecting: Bool {
        [.connected, .connecting, .reasserting].contains(status)
    }

    // MARK: Loading

    /// Loads the app's existing VPN configuration, if any.
    func load() async {
        do {
            let managers = try await NETunnelProviderManager.loadAllFromPreferences()
            manager = managers.first
            updateStatus()
        } catch {
            log.log("Loading VPN preferences failed: \(error.localizedDescription)", .error)
        }
    }

    private func statusChanged() {
        updateStatus()
    }

    private func updateStatus() {
        let newStatus = manager?.connection.status ?? .invalid
        if newStatus != status { log.log("VPN status: \(newStatus.label)") }
        status = newStatus
        connectedDate = manager?.connection.connectedDate
        if newStatus == .connected { disconnectError = nil }
        if newStatus == .disconnected, [.connecting, .connected, .reasserting].contains(previousStatus) {
            fetchDisconnectReason()
        }
        previousStatus = newStatus
    }

    private func fetchDisconnectReason() {
        guard let connection = manager?.connection else { return }
        connection.fetchLastDisconnectError { [weak self] error in
            guard let error else { return }
            let message = (error as NSError).localizedDescription
            Task { @MainActor in
                self?.log.log("Disconnected with error: \(message)", .error)
                self?.disconnectError = message
            }
        }
    }

    // MARK: Connect

    func connect(to server: Server) async throws {
        isPreparing = true
        disconnectError = nil
        defer { isPreparing = false }
        log.log("Connecting to server \(server.id)")

        var privateKey = try await registeredPrivateKey()
        var profile = try await client.getVpnProfile(serverId: server.id)
        if profile.wireguard != nil, profile.wireguard?.address == nil {
            // The API doesn't know this device's key (device revoked, or the
            // account changed): register again once and refetch.
            log.log("Profile has no WireGuard address; registering the key again")
            keyRegistered = false
            privateKey = try await registeredPrivateKey()
            profile = try await client.getVpnProfile(serverId: server.id)
        }

        let payload = try TunnelConfigBuilder.payload(profile: profile, server: server, privateKey: privateKey)
        let manager = try await saveConfiguration(payload: payload, endpoint: profile.wireguard?.endpoint)
        try manager.connection.startVPNTunnel()
        log.log("Tunnel start requested")
    }

    func disconnect() {
        log.log("Disconnect requested")
        manager?.connection.stopVPNTunnel()
    }

    /// The private key, registering it with the API on first use.
    private func registeredPrivateKey() async throws -> String {
        let stored = keyStore.load()
        if let stored, keyRegistered { return stored }
        do {
            // An existing key is re-registered; otherwise the SDK generates one.
            // On 409 wireguard_key_in_use the SDK retries once with a fresh pair.
            let existing = try stored.map { try WireGuardKeyPair(privateKey: $0) }
            let registration = try await client.registerWireGuardKey(existing)
            try keyStore.save(registration.keyPair.privateKey)
            keyRegistered = true
            log.log("WireGuard key registered")
            return registration.keyPair.privateKey
        } catch let error as VPNBuilderError where error.code == VPNBuilderError.Code.wireguardKeyInUse {
            // Still clashing after the SDK's retry: start from scratch next time.
            keyStore.delete()
            keyRegistered = false
            throw error
        }
    }

    private func saveConfiguration(payload: TunnelPayload, endpoint: String?) async throws -> NETunnelProviderManager {
        let manager = self.manager ?? NETunnelProviderManager()
        let proto = (manager.protocolConfiguration as? NETunnelProviderProtocol) ?? NETunnelProviderProtocol()
        proto.providerBundleIdentifier = BrandConfig.tunnelBundleIdentifier
        proto.serverAddress = endpoint.map(TunnelConfigBuilder.endpointHost) ?? payload.serverName
        proto.providerConfiguration = try payload.providerConfiguration()
        manager.protocolConfiguration = proto
        manager.localizedDescription = BrandConfig.displayName
        manager.isEnabled = true

        // The first save shows the system "Add VPN Configurations" prompt.
        // "Don't Allow" fails with NEVPNError.configurationReadWriteFailed.
        try await manager.saveToPreferences()
        // Reload after saving, or the first start can fail with
        // "configuration is stale".
        try await manager.loadFromPreferences()
        self.manager = manager
        updateStatus()
        return manager
    }

    // MARK: Sign out

    /// Stops the tunnel, removes the VPN configuration and forgets the key.
    func removeConfiguration() async {
        manager?.connection.stopVPNTunnel()
        if let manager {
            do { try await manager.removeFromPreferences() } catch {
                log.log("Removing VPN configuration failed: \(error.localizedDescription)", .error)
            }
        }
        manager = nil
        keyStore.delete()
        keyRegistered = false
        updateStatus()
    }

    // MARK: Diagnostics

    /// Appends the tunnel's WireGuard counters to the log (for support).
    func logRuntimeStats() async {
        guard status == .connected, let session = manager?.connection as? NETunnelProviderSession else { return }
        let uapi: String? = await withCheckedContinuation { continuation in
            do {
                try session.sendProviderMessage(Data("stats".utf8)) { data in
                    continuation.resume(returning: data.flatMap { String(data: $0, encoding: .utf8) })
                }
            } catch {
                continuation.resume(returning: nil)
            }
        }
        guard let uapi else { return }
        let interesting = uapi.split(separator: "\n").filter {
            $0.hasPrefix("rx_bytes") || $0.hasPrefix("tx_bytes") || $0.hasPrefix("last_handshake_time_sec")
        }
        log.log("WireGuard stats: \(interesting.joined(separator: ", "))")
    }
}

extension NEVPNStatus {
    var label: String {
        switch self {
        case .invalid: return "Not set up"
        case .disconnected: return "Disconnected"
        case .connecting: return "Connecting…"
        case .connected: return "Connected"
        case .reasserting: return "Reconnecting…"
        case .disconnecting: return "Disconnecting…"
        @unknown default: return "Unknown"
        }
    }
}
