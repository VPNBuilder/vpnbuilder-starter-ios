import SwiftUI

/// A full-width button style used for primary actions.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(.white)
            .background(BrandConfig.accentColor.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// A rounded card background.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// An inline error or notice.
struct MessageText: View {
    let text: String
    var isError = true

    var body: some View {
        Label(text, systemImage: isError ? "exclamationmark.triangle.fill" : "info.circle.fill")
            .font(.footnote)
            .foregroundStyle(isError ? Color.red : Color.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Shown in Debug builds while Config/Brand.xcconfig still has the placeholder app key.
struct AppKeyWarning: View {
    var body: some View {
        if BrandConfig.isAppKeyPlaceholder {
            Label {
                Text("No app key yet. Set **BRAND_APP_KEY** in Config/Local.xcconfig (see README). API calls will fail until you do.")
            } icon: {
                Image(systemName: "key.fill")
            }
            .font(.footnote)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

extension View {
    /// Email field behaviour (no capitals, no autocorrect, email keyboard).
    func emailField() -> some View {
        self
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}
