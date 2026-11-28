import Foundation

/// The app's recent log lines, kept in memory only, so a report can show what happened just before it.
/// Nothing is written to disk or sent anywhere until the person taps Send.
public final class LogBuffer: @unchecked Sendable {
    public static let shared = LogBuffer()

    public let capacity: Int
    private let lock = NSLock()
    private var lines: [String] = []

    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    public init(capacity: Int = 300) {
        self.capacity = capacity
    }

    /// Adds a line, stamped with the time. Long lines are cut at 500 characters.
    public func append(_ message: String, at date: Date = Date()) {
        let line = "\(Self.stamp.string(from: date)) \(message.prefix(500))"
        lock.lock()
        defer { lock.unlock() }
        lines.append(line)
        if lines.count > capacity { lines.removeFirst(lines.count - capacity) }
    }

    /// The lines kept so far, oldest first.
    public func snapshot() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return lines
    }

    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        lines.removeAll()
    }
}
