import SwiftUI
import VPNBuilder

/// WireGuard servers, by country.
struct ServerPickerView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var vpn: VPNController
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var filtered: [Server] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return model.servers }
        return model.servers.filter { ServerList.title($0).localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                if let error = model.serverListError {
                    MessageText(text: error)
                }
                ForEach(filtered) { server in
                    Button {
                        select(server)
                    } label: {
                        HStack(spacing: 12) {
                            Text(ServerList.flag(countryCode: server.country.code)).font(.title2)
                            VStack(alignment: .leading) {
                                Text(server.city ?? ServerList.countryName(server))
                                Text(ServerList.countryName(server)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let load = server.load {
                                Text("\(load)%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            if server.id == model.selectedServerId {
                                Image(systemName: "checkmark").foregroundStyle(BrandConfig.accentColor)
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
            .overlay {
                if model.isLoadingServers && model.servers.isEmpty { ProgressView() }
            }
            .searchable(text: $search, prompt: "Country or city")
            .refreshable { await model.loadServers() }
            .navigationTitle("Servers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func select(_ server: Server) {
        let changed = server.id != model.selectedServerId
        model.selectedServerId = server.id
        dismiss()
        // Switching server while connected: reconnect to the new one.
        if changed, vpn.isConnectedOrConnecting {
            Task {
                vpn.disconnect()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await model.connect()
            }
        }
    }
}
