import SwiftUI

/// Brand settings, read from Info.plist. Set them in Config/Brand.xcconfig
/// (or Config/Local.xcconfig), not here.
enum BrandConfig {
    private static func info(_ key: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "").trimmingCharacters(in: .whitespaces)
    }

    static var displayName: String {
        let name = info("CFBundleDisplayName")
        return name.isEmpty ? "VPN" : name
    }

    static var apiBaseURL: URL {
        URL(string: info("BrandAPIBaseURL")) ?? URL(string: "https://mercury.vpnbuilder.org")!
    }

    static var appKey: String { info("BrandAppKey") }

    /// True while the app key is still the placeholder from Brand.xcconfig.
    /// Release builds refuse to build in that state (scripts/check-app-key.sh).
    static var isAppKeyPlaceholder: Bool {
        appKey.isEmpty || appKey.contains("REPLACE_ME")
    }

    static var appGroup: String { SharedConfig.appGroup }

    /// Bundle id of the Packet Tunnel extension ($(BRAND_BUNDLE_ID_PREFIX).vpn.tunnel).
    static var tunnelBundleIdentifier: String { (Bundle.main.bundleIdentifier ?? "") + ".tunnel" }

    static var accentColor: Color { Color(hex: info("BrandAccentColor")) ?? .accentColor }

    static var appVersion: String { info("CFBundleShortVersionString") }
    static var buildNumber: String { info("CFBundleVersion") }
}

extension Color {
    /// "2F6BFF" or "#2F6BFF".
    init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
