import Foundation

/// A tester link from fixbot (Settings → Tester links), such as `https://fixbot.example.com/r/AbC123`.
/// The app sends reports to the organization and repository the link belongs to.
public struct FixbotLink: Equatable, Sendable {
    /// The fixbot site, for example `https://fixbot.example.com`.
    public let baseURL: URL
    /// The link's token: the last part of its path.
    public let token: String

    /// Nil unless `string` is a tester link. Plain `http` is accepted only for a server on this machine or
    /// the local network (for trying fixbot out): screenshots and logs never travel unencrypted otherwise.
    public init?(_ string: String) {
        guard let url = URL(string: string.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(),
              let host = url.host?.lowercased(), !host.isEmpty
        else { return nil }
        let local = host == "localhost" || host == "127.0.0.1" || host == "::1" || host.hasSuffix(".local")
        guard scheme == "https" || (scheme == "http" && local) else { return nil }

        let parts = url.path.split(separator: "/").map(String.init)
        guard parts.count >= 2, parts[parts.count - 2] == "r" else { return nil }
        let token = parts[parts.count - 1]
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_")
        guard !token.isEmpty, token.unicodeScalars.allSatisfy(allowed.contains) else { return nil }

        var base = URLComponents()
        base.scheme = scheme
        base.host = url.host
        base.port = url.port
        // Keep a path prefix in case fixbot is served under one (https://example.com/fixbot/r/…).
        let prefix = parts.dropLast(2).joined(separator: "/")
        base.path = prefix.isEmpty ? "" : "/" + prefix
        guard let baseURL = base.url else { return nil }
        self.baseURL = baseURL
        self.token = token
    }
}
