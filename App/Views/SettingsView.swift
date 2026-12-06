import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            Form {
                if let user = model.user {
                    Section("Account") {
                        LabeledContent("Email", value: user.email)
                        LabeledContent("Plan", value: user.subscription.active ? (user.subscription.type?.capitalized ?? "Active") : "None")
                        if let url = user.subscription.manageURL.flatMap(URL.init(string:)) {
                            Link("Manage subscription", destination: url)
                        }
                    }
                }

                Section("Support") {
                    NavigationLink("Send logs to support") { SendLogsView() }
                    if let email = model.links?.supportEmail, let url = URL(string: "mailto:\(email)") {
                        Link("Email \(email)", destination: url)
                    }
                }

                if let links = model.links {
                    Section("About") {
                        link("Help", links.help)
                        link("Privacy policy", links.privacy)
                        link("Terms of service", links.terms)
                        link("Website", links.website)
                    }
                }

                Section {
                    LabeledContent("Version", value: "\(BrandConfig.appVersion) (\(BrandConfig.buildNumber))")
                }

                Section {
                    Button("Sign out", role: .destructive) { confirmSignOut = true }
                } footer: {
                    Text("Signing out disconnects the VPN and removes its configuration from this device.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Sign out?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) {
                    Task {
                        await model.signOut()
                        dismiss()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func link(_ title: String, _ value: String?) -> some View {
        if let url = value.flatMap(URL.init(string:)) {
            Link(title, destination: url)
        }
    }
}

/// Sends the app's and tunnel's logs (scrubbed) to the brand's support team.
struct SendLogsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var message = ""
    @State private var contactEmail = ""
    @State private var isSending = false
    @State private var reference: String?
    @State private var errorMessage: String?
    @State private var showPreview = false

    var body: some View {
        Form {
            Section {
                TextField("What went wrong?", text: $message, axis: .vertical)
                    .lineLimit(3...8)
                if model.user == nil {
                    TextField("Your email (optional)", text: $contactEmail).emailField()
                }
            } footer: {
                Text("Logs include connection events and errors. Keys, passwords, email and IP addresses are removed before sending.")
            }

            Section {
                Button("Preview logs") { showPreview = true }
                Button {
                    Task { await send() }
                } label: {
                    HStack {
                        Text("Send")
                        if isSending { Spacer(); ProgressView() }
                    }
                }
                .disabled(isSending)
            }

            if let reference {
                Section("Sent") {
                    Text("Thanks. Your reference is **\(reference)**. Quote it if you contact support.")
                    Button("Copy reference") { UIPasteboard.general.string = reference }
                }
            }
            if let errorMessage {
                Section { MessageText(text: errorMessage) }
            }
        }
        .navigationTitle("Send logs")
        .sheet(isPresented: $showPreview) {
            NavigationStack {
                ScrollView {
                    Text(LogScrubber.scrub(AppLog.combinedLogs()))
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .padding()
                }
                .navigationTitle("Logs")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { showPreview = false } }
                }
            }
        }
    }

    private func send() async {
        isSending = true
        errorMessage = nil
        defer { isSending = false }
        do {
            reference = try await model.sendLogs(message: message, contactEmail: contactEmail)
            AppLog.shared.log("Logs sent, reference \(reference ?? "")")
        } catch {
            errorMessage = UserMessage.from(error)
        }
    }
}
