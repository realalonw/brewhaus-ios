import Foundation

/// A report the person is about to send.
public struct ReportDraft: Sendable {
    public var text: String
    public var name: String?
    /// JPEG or PNG bytes of the screen they were on.
    public var screenshot: Data?
    /// Device and app details, such as `["model": "iPhone16,2", "os": "iOS 26.5"]`.
    public var device: [String: String]
    /// Recent app log lines. They're cleaned of personal data before they leave the device.
    public var logs: [String]

    public init(text: String, name: String? = nil, screenshot: Data? = nil, device: [String: String] = [:], logs: [String] = []) {
        self.text = text
        self.name = name
        self.screenshot = screenshot
        self.device = device
        self.logs = logs
    }
}

/// What fixbot returns for a new report: its id, and the private key that lets this device follow it.
public struct SentReport: Codable, Equatable, Sendable {
    public let reportId: String
    public let key: String

    public init(reportId: String, key: String) {
        self.reportId = reportId
        self.key = key
    }
}

/// Where a report stands, in plain words. The reporter sees only their own report.
public struct ReportStatus: Decodable, Equatable, Sendable {
    public struct FollowUp: Decodable, Equatable, Sendable {
        public let question: String
        public let answer: String
    }

    public let reportId: String
    public let createdAt: String
    public let text: String
    public let name: String?
    /// "queued", "working", "question", "ready", "shipped", "closed" or "team".
    public let state: String
    public let label: String
    public let detail: String
    /// fixbot's question, when `state` is "question".
    public let question: String?
    public let followUp: FollowUp?

    /// Still being worked on: worth checking again soon.
    public var isInProgress: Bool { state == "queued" || state == "working" }
    /// fixbot is waiting for the reporter's answer.
    public var needsAnswer: Bool { state == "question" && question != nil }
}

/// A report sent from this device, kept so the person can come back to it.
public struct StoredReport: Codable, Equatable, Identifiable, Sendable {
    public let reportId: String
    public let key: String
    /// The start of what they wrote, for the list.
    public let text: String
    public let date: Date

    public var id: String { reportId }
    public var sent: SentReport { SentReport(reportId: reportId, key: key) }

    public init(reportId: String, key: String, text: String, date: Date) {
        self.reportId = reportId
        self.key = key
        self.text = text
        self.date = date
    }
}
