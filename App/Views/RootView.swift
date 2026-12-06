import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            switch model.phase {
            case .launching:
                ProgressView()
                    .controlSize(.large)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .updateRequired:
                UpdateRequiredView()
            case .signedOut:
                AuthView()
            case .signedIn:
                HomeView()
            }
        }
        .task { await model.start() }
    }
}
