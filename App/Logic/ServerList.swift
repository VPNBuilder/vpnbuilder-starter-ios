import Foundation
import VPNBuilder

/// Server list helpers: the picker shows WireGuard servers, by country.
enum ServerList {
    /// WireGuard-capable servers, sorted for the picker.
    static func wireGuardServers(_ servers: [Server]) -> [Server] {
        sorted(servers.filter(\.supportsWireGuard))
    }

    /// Country name, then city, then lowest load (unknown load last), then id.
    static func sorted(_ servers: [Server]) -> [Server] {
        servers.sorted { a, b in
            let countryOrder = countryName(a).localizedStandardCompare(countryName(b))
            if countryOrder != .orderedSame { return countryOrder == .orderedAscending }
            let cityOrder = (a.city ?? "").localizedStandardCompare(b.city ?? "")
            if cityOrder != .orderedSame { return cityOrder == .orderedAscending }
            switch (a.load, b.load) {
            case let (x?, y?) where x != y: return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.id < b.id
            }
        }
    }

    static func countryName(_ server: Server) -> String {
        server.country.name ?? server.country.code?.uppercased() ?? ""
    }

    /// "London, United Kingdom", or whichever part is known.
    static func title(_ server: Server) -> String {
        let parts = [server.city, server.country.name ?? server.country.code].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? "Server \(server.id)" : parts.joined(separator: ", ")
    }

    /// The flag emoji for an ISO 3166-1 alpha-2 code ("GB" → 🇬🇧), or 🌐.
    static func flag(countryCode: String?) -> String {
        guard let code = countryCode?.uppercased(), code.count == 2,
              code.unicodeScalars.allSatisfy({ ("A"..."Z").contains($0) }) else { return "🌐" }
        // "UK" isn't ISO but some feeds use it.
        let iso = code == "UK" ? "GB" : code
        return String(String.UnicodeScalarView(iso.unicodeScalars.compactMap {
            Unicode.Scalar(0x1F1E6 + $0.value - 0x41)
        }))
    }
}
