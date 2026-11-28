import Foundation

/// Errors raised while validating a Beszel hub address.
///
/// Kept separate from `BeszelError` so this file can be compiled by the pure
/// logic tests without pulling in `URLSession`.
enum BeszelURLError: LocalizedError, Equatable {
    case invalidURL
    case insecureHTTP

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The hub URL is not valid."
        case .insecureHTTP:
            return """
            The hub URL uses plain HTTP. Beszel sends your password and Cloudflare \
            Access client secret with every request, so HTTP is only allowed for \
            this Mac (localhost or 127.0.0.1). Change the hub URL to HTTPS.
            """
        }
    }
}

/// Normalises a user-entered Beszel hub address.
enum BeszelURL {
    /// Returns an HTTPS base URL for remote hubs.
    ///
    /// - Adds `https://` when the input has no scheme.
    /// - Strips trailing slashes.
    /// - Allows `http://` only for loopback hosts, where the traffic cannot
    ///   leave the machine.
    static func normalizedBase(_ raw: String) throws -> URL {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw BeszelURLError.invalidURL }

        if !text.contains("://") {
            text = "https://\(text)"
        }
        while text.hasSuffix("/") {
            text.removeLast()
        }

        guard let components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host,
              !host.isEmpty,
              let url = components.url
        else { throw BeszelURLError.invalidURL }

        if scheme == "http", !isLoopback(host) {
            throw BeszelURLError.insecureHTTP
        }
        return url
    }

    private static func isLoopback(_ rawHost: String) -> Bool {
        var host = rawHost.lowercased()
        if host.hasPrefix("["), host.hasSuffix("]") {
            host.removeFirst()
            host.removeLast()
        }

        if host == "localhost" || host == "::1" {
            return true
        }

        // 127.0.0.0/8: exactly four numeric octets, each in range. Requiring
        // the whole host to be an IPv4 literal stops names such as
        // "127.0.0.1.evil.example" from being treated as loopback.
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4, parts[0] == "127" else { return false }
        return parts.dropFirst().allSatisfy { part in
            !part.isEmpty
                && part.allSatisfy(\.isNumber)
                && (Int(part).map { $0 <= 255 } ?? false)
        }
    }
}
