import AlarmCore
import Foundation
import os

/// Logging to the unified log (read with `scripts/device.sh logs`) **and** to a persistent event
/// file in `Library/Logs/events.log` (pull with `scripts/device.sh pull-log`), so intermittent
/// failures — e.g. an alarm overnight — can be analysed afterwards.
/// A static utility like `Logger` itself; holds no app state (AGENTS.md §1 singleton rule).
enum Log {
    enum Category: String {
        case app, ring, audio, alarmKit = "alarmkit"
    }

    static func event(_ category: Category, _ message: String) {
        Logger(subsystem: "com.endrest.headphonealarm", category: category.rawValue)
            .notice("\(message, privacy: .public)")
        EventFile.shared.append("[\(category.rawValue)] \(message)")
    }

    static func describe(_ route: AudioRoute) -> String {
        route.outputs.isEmpty
            ? "no outputs"
            : route.outputs.map { "\($0.name)[\($0.kind.rawValue)]" }.joined(separator: " + ")
    }

    static func recentEvents(_ count: Int) -> [String] {
        EventFile.shared.tail(count)
    }
}

/// Append-only text file, capped in size; all I/O on one serial queue.
private final class EventFile: @unchecked Sendable {
    // @unchecked: `url` and `queue` are immutable; the file is only touched on `queue`.
    static let shared = EventFile()

    private static let maximumBytes = 512 * 1024
    private let queue = DispatchQueue(label: "com.endrest.headphonealarm.eventlog")
    private let url: URL = {
        let directory = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appending(path: "Logs")
        // Failing to create the directory only disables the file log; os_log still works.
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appending(path: "events.log")
    }()
    private let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        formatter.timeZone = .current
        return formatter
    }()

    func append(_ line: String) {
        let stamped = "\(formatter.string(from: Date())) \(line)\n"
        queue.async { [url] in
            guard let data = stamped.data(using: .utf8) else { return }
            if let handle = try? FileHandle(forWritingTo: url) {
                handle.seekToEndOfFile()
                handle.write(data)
                try? handle.close()
            } else {
                try? data.write(to: url)
            }
            Self.truncateIfNeeded(url)
        }
    }

    func tail(_ count: Int) -> [String] {
        queue.sync {
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
            return Array(text.split(separator: "\n").suffix(count).map(String.init))
        }
    }

    /// Keeps the newest half once the file exceeds the cap.
    private static func truncateIfNeeded(_ url: URL) {
        guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int,
              size > maximumBytes, let data = try? Data(contentsOf: url) else { return }
        try? data.suffix(maximumBytes / 2).write(to: url, options: .atomic)
    }
}
