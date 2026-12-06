import NetworkExtension
import SwiftUI
import VPNBuilder

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var vpn: VPNController
    @State private var showServers = false
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let announcement = model.announcement {
                        AnnouncementBanner(announcement: announcement) { model.dismissAnnouncement() }
                    }

                    ConnectButton()
                        .padding(.vertical, 16)

                    if let message = model.connectError ?? vpn.disconnectError {
                        MessageText(text: message)
                    }

                    serverRow

                    if model.user != nil && !model.hasActivePlan {
                        NoPlanCard()
                    }

                    AccountCard()
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(BrandConfig.displayName)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
            }
            .refreshable { await model.refreshAfterSignIn() }
            .sheet(isPresented: $showServers) { ServerPickerView() }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }

    private var serverRow: some View {
        Button { showServers = true } label: {
            Card {
                HStack(spacing: 12) {
                    if let server = model.selectedServer {
                        Text(ServerList.flag(countryCode: server.country.code)).font(.largeTitle)
                        VStack(alignment: .leading) {
                            Text(ServerList.title(server)).font(.headline)
                            Text("WireGuard").font(.caption).foregroundStyle(.secondary)
                        }
                    } else if model.isLoadingServers {
                        ProgressView()
                        Text("Loading servers…").foregroundStyle(.secondary)
                    } else {
                        Image(systemName: "globe").font(.title)
                        Text(model.serverListError ?? "Choose a server").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(vpn.isPreparing)
    }
}

/// The big Connect / Disconnect button, driven by `NEVPNStatus`.
struct ConnectButton: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var vpn: VPNController

    private var isBusy: Bool {
        vpn.isPreparing || [.connecting, .disconnecting, .reasserting].contains(vpn.status)
    }

    private var title: String {
        if vpn.isPreparing { return "Preparing…" }
        switch vpn.status {
        case .connected: return "Disconnect"
        case .connecting, .reasserting, .disconnecting: return vpn.status.label
        default: return "Connect"
        }
    }

    private var statusText: String {
        vpn.isPreparing ? "Getting ready…" : (vpn.status == .invalid ? "Not connected" : vpn.status.label)
    }

    var body: some View {
        VStack(spacing: 16) {
            Button {
                if vpn.isConnectedOrConnecting {
                    vpn.disconnect()
                } else {
                    Task { await model.connect() }
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(vpn.status == .connected ? BrandConfig.accentColor : Color(.secondarySystemGroupedBackground))
                        .shadow(color: .black.opacity(0.1), radius: 12, y: 4)
                    VStack(spacing: 8) {
                        if isBusy {
                            ProgressView().controlSize(.large)
                        } else {
                            Image(systemName: "power").font(.system(size: 44, weight: .semibold))
                        }
                        Text(title).font(.headline)
                    }
                    .foregroundStyle(vpn.status == .connected ? Color.white : BrandConfig.accentColor)
                }
                .frame(width: 180, height: 180)
            }
            .buttonStyle(.plain)
            .disabled(vpn.isPreparing || vpn.status == .disconnecting || (model.selectedServer == nil && !vpn.isConnectedOrConnecting))
            .accessibilityLabel(title)

            HStack(spacing: 6) {
                Circle().fill(vpn.status == .connected ? Color.green : Color.secondary).frame(width: 8, height: 8)
                Text(statusText).font(.subheadline).foregroundStyle(.secondary)
                if vpn.status == .connected, let since = vpn.connectedDate {
                    Text(since, style: .timer).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// Account and plan status.
struct AccountCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Card {
            Text("Account").font(.headline)
            if let user = model.user {
                Text(user.email).foregroundStyle(.secondary)
                let subscription = user.subscription
                HStack {
                    Image(systemName: subscription.active ? "checkmark.seal.fill" : "xmark.seal")
                        .foregroundStyle(subscription.active ? Color.green : Color.secondary)
                    Text(subscription.active ? (subscription.type.map { "\($0.capitalized) plan" } ?? "Active plan") : "No active plan")
                }
                .font(.subheadline)
                if subscription.active, let expires = subscription.expiresAt {
                    Text("Renews or ends \(expires.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else {
                ProgressView()
            }
        }
    }
}

/// Shown when the account has no active plan.
struct NoPlanCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Card {
            Label("No active plan", systemImage: "creditcard").font(.headline)
            Text("You need a plan to connect. Choose one on our website, then pull down here to refresh.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            // TODO(billing): this starter doesn't sell plans in the app. To add
            // in-app purchases, integrate StoreKit 2 or RevenueCat here and link
            // purchases to the account with `user.revenuecatAppUserId` (see
            // README > FAQ > Adding billing). Apple requires in-app purchase for
            // digital subscriptions sold inside an iOS app.
            if let url = model.planURL {
                Link(destination: url) { Text("See plans") }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 4)
            }
        }
    }
}

/// The brand's announcement from `getAppConfig()`.
struct AnnouncementBanner: View {
    let announcement: AppConfig.Announcement
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "megaphone.fill").foregroundStyle(BrandConfig.accentColor)
            VStack(alignment: .leading, spacing: 4) {
                Text(announcement.title).font(.subheadline.bold())
                if let body = announcement.body, !body.isEmpty {
                    Text(body).font(.footnote).foregroundStyle(.secondary)
                }
                if let url = announcement.url.flatMap(URL.init(string:)) {
                    Link("Learn more", destination: url).font(.footnote.bold())
                }
            }
            Spacer(minLength: 0)
            Button(action: onDismiss) { Image(systemName: "xmark").font(.footnote) }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Dismiss")
        }
        .padding()
        .background(BrandConfig.accentColor.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
