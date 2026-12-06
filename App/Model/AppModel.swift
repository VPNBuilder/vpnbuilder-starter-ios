import Foundation
import VPNBuilder

/// App state: start-up config, the signed-in user, servers and the selection.
@MainActor
final class AppModel: ObservableObject {
    enum Phase: Equatable {
        case launching
        case updateRequired
        case signedOut
        case signedIn
    }

    @Published private(set) var phase: Phase = .launching
    @Published private(set) var appConfig: AppConfig?
    @Published private(set) var user: User?
    @Published private(set) var servers: [Server] = []
    @Published private(set) var isLoadingServers = false
    @Published var serverListError: String?
    @Published var connectError: String?
    @Published var selectedServerId: Int? {
        didSet { UserDefaults.standard.set(selectedServerId, forKey: Keys.selectedServer) }
    }
    @Published private(set) var dismissedAnnouncementId: String? {
        didSet { UserDefaults.standard.set(dismissedAnnouncementId, forKey: Keys.dismissedAnnouncement) }
    }

    let client: VPNBuilderClient
    let vpn: VPNController
    private let log = AppLog.shared

    private enum Keys {
        static let selectedServer = "selectedServerId"
        static let dismissedAnnouncement = "dismissedAnnouncementId"
    }

    init() {
        client = VPNBuilderClient(configuration: VPNBuilderConfiguration(
            baseURL: BrandConfig.apiBaseURL,
            appKey: BrandConfig.appKey
            // The token store defaults to KeychainTokenStore() with no access
            // group: the account token is private to the app, never shared
            // with the tunnel extension.
        ))
        vpn = VPNController(client: client)
        selectedServerId = UserDefaults.standard.object(forKey: Keys.selectedServer) as? Int
        dismissedAnnouncementId = UserDefaults.standard.string(forKey: Keys.dismissedAnnouncement)
    }

    // MARK: Start-up

    func start() async {
        log.log("App start \(BrandConfig.appVersion) (\(BrandConfig.buildNumber))")
        await vpn.load()
        if BrandConfig.isAppKeyPlaceholder {
            // Nothing will work without a real app key; the sign-in screen says so.
            log.log("No app key configured (BRAND_APP_KEY is the placeholder)", .error)
            phase = client.isSignedIn ? .signedIn : .signedOut
            return
        }
        do {
            let config = try await client.getAppConfig()
            appConfig = config
            if AppVersion.requiresUpdate(current: BrandConfig.appVersion, minSupported: config.minSupportedVersion) {
                log.log("Update required: \(BrandConfig.appVersion) < \(config.minSupportedVersion ?? "")")
                phase = .updateRequired
                return
            }
        } catch {
            // Don't lock people out when the config can't be fetched (offline);
            // the next launch tries again.
            log.log("getAppConfig failed: \(error.localizedDescription)", .error)
        }
        if client.isSignedIn {
            phase = .signedIn
            await refreshAfterSignIn()
        } else {
            phase = .signedOut
        }
    }

    var announcement: AppConfig.Announcement? {
        guard let announcement = appConfig?.announcement, announcement.id != dismissedAnnouncementId else { return nil }
        return announcement
    }

    func dismissAnnouncement() { dismissedAnnouncementId = appConfig?.announcement?.id }

    var links: AppConfig.Links? { appConfig?.links }

    // MARK: Account

    func signIn(email: String, password: String) async throws {
        let result = try await client.login(email: email, password: password)
        didSignIn(result.user)
    }

    func register(name: String, email: String, password: String) async throws {
        let result = try await client.register(name: name, email: email, password: password)
        didSignIn(result.user)
    }

    func forgotPassword(email: String) async throws {
        try await client.forgotPassword(email: email)
    }

    func resetPassword(email: String, code: String, password: String) async throws {
        let result = try await client.resetPassword(email: email, code: code, password: password)
        didSignIn(result.user)
    }

    private func didSignIn(_ user: User) {
        log.log("Signed in (user \(user.id))")
        self.user = user
        phase = .signedIn
        // TODO(billing): if you add RevenueCat, link purchases to the account:
        // Purchases.shared.logIn(user.revenuecatAppUserId)
        Task { await refreshAfterSignIn() }
    }

    func refreshAfterSignIn() async {
        async let account: Void = refreshAccount()
        async let list: Void = loadServers()
        _ = await (account, list)
    }

    func refreshAccount() async {
        do {
            user = try await client.getMe()
        } catch {
            handle(error, context: "getMe")
        }
    }

    func loadServers() async {
        isLoadingServers = true
        defer { isLoadingServers = false }
        do {
            servers = ServerList.wireGuardServers(try await client.listServers())
            serverListError = servers.isEmpty ? "No WireGuard servers are available yet." : nil
            if selectedServer == nil { selectedServerId = servers.first?.id }
        } catch {
            serverListError = UserMessage.from(error)
            handle(error, context: "listServers")
        }
    }

    var selectedServer: Server? { servers.first { $0.id == selectedServerId } }

    var hasActivePlan: Bool { user?.subscription.active ?? false }

    /// Where to send people with no plan: the brand's account page, else pricing.
    var planURL: URL? {
        [user?.subscription.manageURL, links?.account, links?.pricing]
            .compactMap { $0 }.compactMap(URL.init(string:)).first
    }

    // MARK: VPN

    func connect() async {
        guard let server = selectedServer else {
            connectError = "Pick a server first."
            return
        }
        connectError = nil
        do {
            try await vpn.connect(to: server)
        } catch let error as VPNBuilderError where error.code == VPNBuilderError.Code.subscriptionRequired {
            connectError = UserMessage.from(error)
            await refreshAccount() // shows the "no active plan" card
        } catch {
            connectError = UserMessage.from(error)
            handle(error, context: "connect")
        }
    }

    // MARK: Sign out

    func signOut() async {
        log.log("Signing out")
        await vpn.removeConfiguration()
        do { try await client.logout() } catch { client.clearToken() }
        user = nil
        servers = []
        connectError = nil
        phase = .signedOut
    }

    /// A revoked or expired token: the SDK has already removed it locally.
    private func handle(_ error: Error, context: String) {
        log.log("\(context) failed: \(error.localizedDescription)", .error)
        if case .unauthenticated = error as? VPNBuilderError {
            Task { await signOut() }
        }
    }

    // MARK: Support

    func sendLogs(message: String, contactEmail: String?) async throws -> String {
        await vpn.logRuntimeStats()
        let logs = LogScrubber.scrub(AppLog.combinedLogs())
        return try await client.sendSupportLogs(SupportLogsRequest(
            logs: logs,
            message: message.isEmpty ? nil : message,
            contactEmail: (contactEmail?.isEmpty ?? true) ? user?.email : contactEmail
        ))
    }
}
