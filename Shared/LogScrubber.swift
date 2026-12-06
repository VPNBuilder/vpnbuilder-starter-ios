import Foundation

/// Removes secrets and personal data from log text before it is sent to
/// support: WireGuard keys, tokens, passwords, e-mail addresses and IP
/// addresses.
enum LogScrubber {
    private struct Rule {
        let regex: NSRegularExpression
        let template: String
        init(_ pattern: String, _ template: String) {
            // The patterns are constants, so a failure here is a programming error.
            regex = try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .anchorsMatchLines])
            self.template = template
        }
    }

    private static let rules: [Rule] = [
        // wg-quick secrets: "PrivateKey = …", "PresharedKey = …"
        Rule(#"^(\s*(?:PrivateKey|PresharedKey)\s*=\s*).+$"#, "$1[redacted]"),
        // UAPI secrets: "private_key=…", "preshared_key=…"
        Rule(#"\b((?:private|preshared)_key=)[0-9a-f]+"#, "$1[redacted]"),
        // Authorization headers.
        Rule(#"\b(Bearer\s+)[A-Za-z0-9._~+/=|-]+"#, "$1[redacted]"),
        // key=value / "key": "value" pairs for secrets.
        Rule(#"("?\b(?:token|access_token|password|passwd|secret|private_?key|api_?key)"?\s*[:=]\s*"?)[^"\s,}&]+"#, "$1[redacted]"),
        // 32-byte base64 keys (WireGuard public/private keys).
        Rule(#"(?<![A-Za-z0-9+/])[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=(?![A-Za-z0-9+/=])"#, "[key]"),
        // E-mail addresses.
        Rule(#"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}"#, "[email]"),
        // IPv4 (optionally with a prefix length).
        Rule(#"\b(?:25[0-5]|2[0-4]\d|1?\d?\d)(?:\.(?:25[0-5]|2[0-4]\d|1?\d?\d)){3}\b"#, "[ip]"),
        // IPv6, compressed form (contains "::").
        Rule(#"(?<![0-9a-z:])(?:[0-9a-f]{1,4}(?::[0-9a-f]{1,4})*)?::(?:[0-9a-f]{1,4}(?::[0-9a-f]{1,4})*)?(?![0-9a-z:])"#, "[ip]"),
        // IPv6, full form (4+ groups so clock times like 12:30:45 survive).
        Rule(#"(?<![0-9a-z:])(?:[0-9a-f]{1,4}:){3,7}[0-9a-f]{1,4}(?![0-9a-z:])"#, "[ip]"),
    ]

    static func scrub(_ text: String) -> String {
        rules.reduce(text) { text, rule in
            rule.regex.stringByReplacingMatches(
                in: text,
                range: NSRange(text.startIndex..., in: text),
                withTemplate: rule.template
            )
        }
    }
}
