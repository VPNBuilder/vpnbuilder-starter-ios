import SwiftUI

/// Sign in or create an account.
struct AuthView: View {
    @EnvironmentObject private var model: AppModel

    enum Mode: String, CaseIterable, Identifiable {
        case signIn = "Sign in"
        case register = "Create account"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .signIn
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var showForgotPassword = false

    private var canSubmit: Bool {
        !email.isEmpty && !password.isEmpty && (mode == .signIn || !name.isEmpty) && !isWorking
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header
                    AppKeyWarning()

                    Picker("Mode", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: mode) { _ in errorMessage = nil }

                    VStack(spacing: 12) {
                        if mode == .register {
                            TextField("Name", text: $name)
                                .textContentType(.name)
                                .fieldStyle()
                        }
                        TextField("Email", text: $email)
                            .emailField()
                            .fieldStyle()
                        SecureField("Password", text: $password)
                            .textContentType(mode == .signIn ? .password : .newPassword)
                            .fieldStyle()
                    }

                    if let errorMessage { MessageText(text: errorMessage) }

                    Button {
                        Task { await submit() }
                    } label: {
                        if isWorking { ProgressView().tint(.white) } else { Text(mode.rawValue) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!canSubmit)

                    if mode == .signIn {
                        Button("Forgot password?") { showForgotPassword = true }
                            .font(.subheadline)
                    }
                }
                .padding(24)
            }
            .background(Color(.systemGroupedBackground))
            .sheet(isPresented: $showForgotPassword) {
                ForgotPasswordView(email: email)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(BrandConfig.accentColor)
            Text(BrandConfig.displayName)
                .font(.largeTitle.bold())
            Text(mode == .signIn ? "Sign in to connect." : "Create your account.")
                .foregroundStyle(.secondary)
        }
        .padding(.top, 32)
    }

    private func submit() async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        let email = email.trimmingCharacters(in: .whitespaces)
        do {
            switch mode {
            case .signIn: try await model.signIn(email: email, password: password)
            case .register: try await model.register(name: name, email: email, password: password)
            }
        } catch {
            errorMessage = UserMessage.from(error)
            AppLog.shared.log("\(mode.rawValue) failed: \((error as? LocalizedError)?.errorDescription ?? "\(error)")", .error)
        }
    }
}

extension View {
    func fieldStyle() -> some View {
        self
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
