import Foundation

/// Compares dotted version strings numerically ("1.10.0" > "1.9.2").
///
/// A leading "v" is ignored, as is anything after "-" or "+" (pre-release and
/// build metadata). Missing parts count as 0, so "1.2" == "1.2.0".
enum AppVersion {
    static func components(_ version: String) -> [Int] {
        var core = version.trimmingCharacters(in: .whitespacesAndNewlines)
        if core.first == "v" || core.first == "V" { core.removeFirst() }
        if let cut = core.firstIndex(where: { $0 == "-" || $0 == "+" || $0 == " " }) {
            core = String(core[..<cut])
        }
        return core.split(separator: ".", omittingEmptySubsequences: false).map { part in
            Int(part.prefix(while: \.isNumber)) ?? 0
        }
    }

    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let a = components(lhs), b = components(rhs)
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x < y { return .orderedAscending }
            if x > y { return .orderedDescending }
        }
        return .orderedSame
    }

    /// Whether `version` is older than `other`.
    static func isOlder(_ version: String, than other: String) -> Bool {
        compare(version, other) == .orderedAscending
    }

    /// Whether this build must update: `current` is below `minSupported`.
    /// An empty or missing minimum never forces an update.
    static func requiresUpdate(current: String, minSupported: String?) -> Bool {
        guard let minSupported, !minSupported.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        return isOlder(current, than: minSupported)
    }
}
