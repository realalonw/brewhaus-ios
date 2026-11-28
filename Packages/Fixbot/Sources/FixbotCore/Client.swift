import Foundation

public enum FixbotError: LocalizedError, Equatable {
    /// fixbot answered with an error; the message is written for the person using the app.
    case server(status: Int, message: String)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case let .server(_, message): return message
        case .invalidResponse: return "fixbot sent back something unexpected. Try again in a moment."
        }
    }
}

/// Talks to fixbot's public report endpoints: the same ones the tester link page uses.
public struct FixbotClient: Sendable {
    public let link: FixbotLink
    private let session: URLSession

    public init(link: FixbotLink, session: URLSession = .shared) {
        self.link = link
        self.session = session
    }

    /// Sends a report. Keep the returned key: it's the only way to follow the report.
    public func send(_ draft: ReportDraft) async throws -> SentReport {
        let body = try Self.body(for: draft)
        return try await perform(request("api/public/links/\(link.token)/reports", method: "POST", body: body), as: SentReport.self)
    }

    public func status(of report: SentReport) async throws -> ReportStatus {
        try await perform(request("api/public/reports/\(report.reportId)", key: report.key), as: ReportStatus.self)
    }

    /// Answers fixbot's question. fixbot picks the report back up straight away.
    public func answer(_ text: String, for report: SentReport) async throws -> ReportStatus {
        let body = try JSONEncoder().encode(["answer": text])
        return try await perform(request("api/public/reports/\(report.reportId)/answer", method: "POST", key: report.key, body: body), as: ReportStatus.self)
    }

    // MARK: - wire format

    struct Body: Encodable {
        let text: String
        let name: String?
        let source: String
        let device: [String: String]?
        let logs: [String]?
        let screenshot: String?
    }

    /// The JSON body for a report. Log lines are cleaned here, before anything leaves the device.
    public static func body(for draft: ReportDraft) throws -> Data {
        let name = draft.name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = Body(
            text: draft.text.trimmingCharacters(in: .whitespacesAndNewlines),
            name: name?.isEmpty == false ? name : nil,
            source: "ios-sdk",
            device: draft.device.isEmpty ? nil : draft.device,
            logs: draft.logs.isEmpty ? nil : draft.logs.map(Redactor.clean),
            screenshot: draft.screenshot?.base64EncodedString()
        )
        return try JSONEncoder().encode(body)
    }

    private struct ErrorBody: Decodable {
        let error: String
    }

    private func request(_ path: String, method: String = "GET", key: String? = nil, body: Data? = nil) -> URLRequest {
        var r = URLRequest(url: link.baseURL.appendingPathComponent(path))
        r.httpMethod = method
        r.timeoutInterval = 60
        r.setValue("application/json", forHTTPHeaderField: "accept")
        if let body {
            r.setValue("application/json", forHTTPHeaderField: "content-type")
            r.httpBody = body
        }
        if let key { r.setValue(key, forHTTPHeaderField: "x-report-key") }
        return r
    }

    private func perform<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FixbotError.invalidResponse }
        guard (200 ..< 300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error ?? "fixbot couldn't take that (error \(http.statusCode)). Try again in a moment."
            throw FixbotError.server(status: http.statusCode, message: message)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw FixbotError.invalidResponse
        }
    }
}
