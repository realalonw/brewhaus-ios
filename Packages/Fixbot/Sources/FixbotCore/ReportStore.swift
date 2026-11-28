import Foundation

/// Reports sent from this device for one tester link, so the person can follow them later.
/// Kept in UserDefaults: each entry is a report id and the key that lets this device read its status.
public final class ReportStore: @unchecked Sendable {
    public let token: String
    private let defaults: UserDefaults
    private let lock = NSLock()
    private var storageKey: String { "fixbot.reports.\(token)" }

    public init(token: String, defaults: UserDefaults = .standard) {
        self.token = token
        self.defaults = defaults
    }

    /// Newest first.
    public func all() -> [StoredReport] {
        lock.lock()
        defer { lock.unlock() }
        return load()
    }

    /// Remembers a report (the 30 most recent are kept).
    public func add(_ report: StoredReport) {
        lock.lock()
        defer { lock.unlock() }
        var list = load().filter { $0.reportId != report.reportId }
        list.insert(report, at: 0)
        if let data = try? JSONEncoder().encode(Array(list.prefix(30))) { defaults.set(data, forKey: storageKey) }
    }

    private func load() -> [StoredReport] {
        guard let data = defaults.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([StoredReport].self, from: data)) ?? []
    }
}
