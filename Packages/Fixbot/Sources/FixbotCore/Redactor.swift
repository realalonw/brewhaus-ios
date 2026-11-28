import Foundation

/// Removes personal data from log lines before they leave the device: emails, credentials, card, account
/// and phone numbers, IP addresses and long ids. The fixbot server applies the same rules again.
public enum Redactor {
    private static let rules: [(NSRegularExpression, String)] = [
        // Auth and cookie headers: the whole value.
        (#"\b(authorization|cookie|set-cookie)(["']?\s*[:=]\s*)(["']?)[^"'\n;]+"#, "$1$2$3[redacted]"),
        (#"\b(bearer)\s+[^\s"',;&]+"#, "$1 [redacted]"),
        // Credentials written as key=value or key: value.
        (#"\b(token|access[_-]?token|refresh[_-]?token|api[_-]?key|secret|password|passwd|pwd|session)(["']?\s*[:=]\s*)(["']?)[^\s"',;&]+"#, "$1$2$3[redacted]"),
        (#"\beyJ[\w-]{5,}\.[\w-]{5,}\.[\w-]{5,}"#, "[token]"),
        (#"\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b"#, "[email]"),
        (#"\b(?:\d[ -]?){12,18}\d\b"#, "[number]"),
        (#"(?:\+\d{1,3}[\s.-]?)?\(?\b\d{3}\)?[\s.-]\d{3}[\s.-]\d{4}\b"#, "[phone]"),
        (#"\+\d[\d\s-]{8,14}\d\b"#, "[phone]"),
        (#"\b(?:\d{1,3}\.){3}\d{1,3}\b"#, "[ip]"),
        (#"\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b"#, "[id]"),
        (#"\b[A-Za-z0-9_-]{32,}\b"#, "[token]"),
    ].map { pattern, template in
        // The patterns are constants, so failing to compile one is a programming error.
        (try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive]), template)
    }

    public static func clean(_ line: String) -> String {
        var out = line
        for (regex, template) in rules {
            out = regex.stringByReplacingMatches(in: out, range: NSRange(out.startIndex..., in: out), withTemplate: template)
        }
        return out
    }
}
