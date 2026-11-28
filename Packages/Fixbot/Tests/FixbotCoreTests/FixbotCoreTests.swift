@testable import FixbotCore
import XCTest

final class LinkTests: XCTestCase {
    func testParsesTesterLinks() throws {
        let link = try XCTUnwrap(FixbotLink("https://fixbot.example.com/r/AbC-12_z"))
        XCTAssertEqual(link.baseURL.absoluteString, "https://fixbot.example.com")
        XCTAssertEqual(link.token, "AbC-12_z")

        let prefixed = try XCTUnwrap(FixbotLink("  https://example.com:8443/fixbot/r/tok  "))
        XCTAssertEqual(prefixed.baseURL.absoluteString, "https://example.com:8443/fixbot")

        // Plain http only for a server on this machine or the local network.
        XCTAssertNotNil(FixbotLink("http://localhost:4545/r/tok"))
        XCTAssertNotNil(FixbotLink("http://my-mac.local:4545/r/tok"))
        XCTAssertNil(FixbotLink("http://fixbot.example.com/r/tok"))
    }

    func testRejectsAnythingElse() {
        for bad in ["", "not a url", "https://fixbot.example.com/", "https://fixbot.example.com/r/", "https://fixbot.example.com/x/tok", "https://fixbot.example.com/r/to%20k", "ftp://fixbot.example.com/r/tok"] {
            XCTAssertNil(FixbotLink(bad), bad)
        }
    }
}

final class RedactorTests: XCTestCase {
    func testRemovesPersonalDataAndKeepsTheRest() {
        let cases: [(String, String)] = [
            ("signed in as dana@example.com", "signed in as [email]"),
            ("Authorization: Bearer abc.def.ghi", "Authorization: [redacted]"),
            ("password=hunter2&next=/home", "password=[redacted]&next=/home"),
            ("card 4242 4242 4242 4242 declined", "card [number] declined"),
            ("call (415) 555-0123 or +44 20 7946 0958", "call [phone] or [phone]"),
            ("from 192.168.1.20", "from [ip]"),
            ("user 3f2504e0-4f89-11d3-9a0c-0305e82c3301 opened", "user [id] opened"),
        ]
        for (input, expected) in cases { XCTAssertEqual(Redactor.clean(input), expected, input) }
        let plain = "2026-11-22 12:00:03.551 GET /cart?page=2 200 in 34ms (v1.2.3, build 34)"
        XCTAssertEqual(Redactor.clean(plain), plain)
    }
}

final class LogBufferTests: XCTestCase {
    func testKeepsTheMostRecentLinesStamped() {
        let buffer = LogBuffer(capacity: 3)
        for i in 1 ... 5 { buffer.append("line \(i)") }
        let lines = buffer.snapshot()
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[0].hasSuffix(" line 3"))
        XCTAssertTrue(lines[2].hasSuffix(" line 5"))
        XCTAssertNotNil(lines[0].range(of: #"^\d{2}:\d{2}:\d{2}\.\d{3} "#, options: .regularExpression))
        buffer.append(String(repeating: "x", count: 2000))
        XCTAssertLessThan(buffer.snapshot().last!.count, 520)
    }
}

final class ClientTests: XCTestCase {
    func testReportBodyCleansLogsAndEncodesTheScreenshot() throws {
        let draft = ReportDraft(text: "  The total is wrong  ", name: " ", screenshot: Data([0xFF, 0xD8, 0xFF]), device: ["model": "iPhone16,2"], logs: ["paid as dana@example.com"])
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: try FixbotClient.body(for: draft)) as? [String: Any])
        XCTAssertEqual(json["text"] as? String, "The total is wrong")
        XCTAssertNil(json["name"], "a blank name isn't sent")
        XCTAssertEqual(json["source"] as? String, "ios-sdk")
        XCTAssertEqual(json["device"] as? [String: String], ["model": "iPhone16,2"])
        XCTAssertEqual(json["logs"] as? [String], ["paid as [email]"])
        XCTAssertEqual(json["screenshot"] as? String, "/9j/")
    }

    func testDecodesStatus() throws {
        let data = Data(#"{"reportId":"r1","createdAt":"2026-11-22T12:00:00Z","text":"x","state":"question","label":"One question for you","detail":"…","question":"Which numbers?","followUp":null}"#.utf8)
        let status = try JSONDecoder().decode(ReportStatus.self, from: data)
        XCTAssertTrue(status.needsAnswer)
        XCTAssertFalse(status.isInProgress)
        XCTAssertNil(status.name)
    }
}

final class ReportStoreTests: XCTestCase {
    func testRemembersReportsPerLinkNewestFirst() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "fixbot-tests-\(UUID().uuidString)"))
        let store = ReportStore(token: "tok", defaults: defaults)
        store.add(StoredReport(reportId: "a", key: "k1", text: "first", date: Date(timeIntervalSince1970: 1)))
        store.add(StoredReport(reportId: "b", key: "k2", text: "second", date: Date(timeIntervalSince1970: 2)))
        store.add(StoredReport(reportId: "a", key: "k1", text: "first", date: Date(timeIntervalSince1970: 1)))
        XCTAssertEqual(store.all().map(\.reportId), ["a", "b"])
        XCTAssertEqual(ReportStore(token: "other", defaults: defaults).all(), [])
    }
}
