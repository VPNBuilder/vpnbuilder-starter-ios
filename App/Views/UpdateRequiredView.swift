import SwiftUI

/// Shown when this version is below the brand's `minSupportedVersion`.
struct UpdateRequiredView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "arrow.down.app.fill")
                .font(.system(size: 72))
                .foregroundStyle(BrandConfig.accentColor)
            Text("Update required")
                .font(.title.bold())
            Text("This version of \(BrandConfig.displayName) (\(BrandConfig.appVersion)) is no longer supported. Please update to keep using the VPN.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if let notes = model.appConfig?.notes, !notes.isEmpty {
                Text(notes)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            if let url = model.appConfig?.updateURL.flatMap(URL.init(string:)) {
                Link(destination: url) { Text("Update") }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(24)
    }
}
