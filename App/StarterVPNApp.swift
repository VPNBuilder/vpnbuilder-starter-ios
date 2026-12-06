import SwiftUI

@main
struct StarterVPNApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(model.vpn)
                .tint(BrandConfig.accentColor)
        }
    }
}
