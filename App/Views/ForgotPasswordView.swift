import SwiftUI

/// Forgot password: request a code by email, then set a new password with it.
struct ForgotPasswordView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State var email: String
    @State private var codeSent = false
    @State private var code = ""
    @State private var newPassword = ""
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Email", text: $email)
                        .emailField()
                        .disabled(codeSent)
                } footer: {
                    Text(codeSent
                         ? "We've sent a code to \(email) if it has an account. Enter it below with a new password."
                         : "We'll email you a code to reset your password.")
                }

                if codeSent {
                    Section {
                        TextField("Code", text: $code)
                            .textContentType(.oneTimeCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                        SecureField("New password", text: $newPassword)
                            .textContentType(.newPassword)
                    }
                }

                if let errorMessage {
                    Section { MessageText(text: errorMessage) }
                }

                Section {
                    Button {
                        Task { await submit() }
                    } label: {
                        HStack {
                            Text(codeSent ? "Reset password and sign in" : "Send code")
                            if isWorking { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(isWorking || email.isEmpty || (codeSent && (code.isEmpty || newPassword.isEmpty)))

                    if codeSent {
                        Button("Send a new code") {
                            codeSent = false
                            code = ""
                        }
                    }
                }
            }
            .navigationTitle("Reset password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func submit() async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        let email = email.trimmingCharacters(in: .whitespaces)
        do {
            if codeSent {
                try await model.resetPassword(email: email, code: code.trimmingCharacters(in: .whitespaces), password: newPassword)
                dismiss()
            } else {
                try await model.forgotPassword(email: email)
                codeSent = true
            }
        } catch {
            errorMessage = UserMessage.from(error)
        }
    }
}
