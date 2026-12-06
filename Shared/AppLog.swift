import Foundation
import os

/// A small log the user can send to support (Settings > Send logs).
///
/// The app and the extension each append to their own file in the App Group
/// folder (`Logs/app.log`, `Logs/tunnel.log`), capped at ~256 KB each, so the
/// app can include the tunnel's log in a report. Lines also go to the unified
/// log (Console.app). Logs are scrubbed again before they're sent; still,
/// never log keys, tokens or passwords.
final class AppLog: @unchecked Sendable {
    enum Level: String { case debug = "DEBUG", info = "INFO", error = "ERROR" }

    static let shared = AppLog(fileName: Bundle.main.bundleURL.pathExtension == "appex" ? "tunnel.log" : "app.log")

    private let fileURL: URL?
    private let lock = NSLock()
    private let logger: Logger
    private let maxBytes: Int
    private var memory: [String] = []

    init(fileName: String, directory: URL? = AppLog.defaultDirectory, maxBytes: Int = 256 * 1024) {
        self.maxBytes = maxBytes
        self.fileURL = directory?.appendingPathComponent(fileName)
        self.logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "StarterVPN", category: fileName)
        if let directory {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    /// `<App Group>/Logs`, or the process's Caches folder without an App Group.
    static var defaultDirectory: URL? {
        let base = SharedConfig.sharedContainerURL
            ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        return base?.appendingPathComponent("Logs", isDirectory: true)
    }

    /// Only used while holding `lock`.
    private let timestamp: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    func log(_ message: String, _ level: Level = .info) {
        switch level {
        case .debug: logger.debug("\(message, privacy: .private)")
        case .info: logger.info("\(message, privacy: .private)")
        case .error: logger.error("\(message, privacy: .private)")
        }
        lock.lock(); defer { lock.unlock() }
        let line = "\(timestamp.string(from: Date())) [\(level.rawValue)] \(message)\n"
        guard let fileURL else {
            memory.append(line)
            if memory.count > 2000 { memory.removeFirst(memory.count - 2000) }
            return
        }
        append(line, to: fileURL)
    }

    private func append(_ line: String, to url: URL) {
        let data = Data(line.utf8)
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            let size = (try? handle.seekToEnd()) ?? 0
            try? handle.write(contentsOf: data)
            if Int(size) + data.count > maxBytes { trim(url) }
        } else {
            try? data.write(to: url, options: .atomic)
        }
    }

    /// Keeps the newest half of the file.
    private func trim(_ url: URL) {
        guard let data = try? Data(contentsOf: url), data.count > maxBytes / 2 else { return }
        var tail = data.suffix(maxBytes / 2)
        if let newline = tail.firstIndex(of: UInt8(ascii: "\n")) { tail = tail[(newline + 1)...] }
        try? Data(tail).write(to: url, options: .atomic)
    }

    /// This process's log.
    func contents() -> String {
        lock.lock(); defer { lock.unlock() }
        guard let fileURL else { return memory.joined() }
        return (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
    }

    /// The app's and the tunnel's logs, for a support report (not yet scrubbed).
    static func combinedLogs() -> String {
        guard let dir = defaultDirectory else { return shared.contents() }
        return ["app.log", "tunnel.log"].map { name -> String in
            let text = (try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)) ?? ""
            return "==== \(name) ====\n" + (text.isEmpty ? "(empty)\n" : text)
        }.joined(separator: "\n")
    }

    func clear() {
        lock.lock(); defer { lock.unlock() }
        memory.removeAll()
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
    }
}
