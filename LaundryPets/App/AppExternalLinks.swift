import Foundation
import Network

nonisolated struct AppExternalLinks: Equatable, Sendable {
    static let privacyPolicyInfoKey = "LaundryPetsPrivacyPolicyURL"
    static let supportInfoKey = "LaundryPetsSupportURL"

    let privacyPolicyURL: URL?
    let supportURL: URL?

    init(
        privacyPolicyURL: URL? = nil,
        supportURL: URL? = nil
    ) {
        self.privacyPolicyURL = Self.validatedURL(privacyPolicyURL)
        self.supportURL = Self.validatedURL(supportURL)
    }

    init(infoDictionary: [String: Any]) {
        self.init(
            privacyPolicyURL: Self.parsedURL(
                from: infoDictionary[Self.privacyPolicyInfoKey]
            ),
            supportURL: Self.parsedURL(
                from: infoDictionary[Self.supportInfoKey]
            )
        )
    }

    private static func parsedURL(from value: Any?) -> URL? {
        guard let string = value as? String else { return nil }

        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        return URL(string: trimmed)
    }

    private static func validatedURL(_ url: URL?) -> URL? {
        guard
            let url,
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
            components.scheme?.lowercased() == "https",
            let host = components.host?.trimmingCharacters(in: .whitespacesAndNewlines),
            !host.isEmpty,
            components.user == nil,
            components.password == nil,
            Self.isValidPort(in: components),
            Self.isValidHost(host, for: url)
        else {
            return nil
        }

        return url
    }

    private static func isValidPort(in components: URLComponents) -> Bool {
        guard components.rangeOfPort != nil else { return true }
        guard let port = components.port else { return false }
        return (1...65_535).contains(port)
    }

    private static func isValidHost(_ decodedHost: String, for url: URL) -> Bool {
        if decodedHost.hasPrefix("[") || decodedHost.hasSuffix("]") {
            guard
                decodedHost.hasPrefix("["),
                decodedHost.hasSuffix("]")
            else {
                return false
            }

            let literal = String(decodedHost.dropFirst().dropLast())
            return isValidIPv6Literal(literal)
        }

        guard !decodedHost.contains(":") else { return false }

        // Foundation's decoded host representation is ASCII/punycode for DNS
        // and IDN names. Validating that canonical form rejects decoded
        // delimiters and controls without rejecting legitimate international
        // domains.
        guard
            let canonicalHost = url.host(percentEncoded: false),
            !canonicalHost.isEmpty
        else {
            return false
        }

        if IPv4Address(canonicalHost) != nil {
            return true
        }
        if canonicalHost.allSatisfy({ $0.isNumber || $0 == "." }) {
            return false
        }

        return isValidDNSHost(canonicalHost)
    }

    private static func isValidIPv6Literal(_ literal: String) -> Bool {
        if let zoneSeparator = literal.firstIndex(of: "%") {
            let zone = literal[literal.index(after: zoneSeparator)...]
            guard
                !zone.isEmpty,
                zone.allSatisfy({ character in
                    character.isASCII
                        && (character.isLetter
                            || character.isNumber
                            || "-._~".contains(character))
                })
            else {
                return false
            }
        }

        return IPv6Address(literal) != nil
    }

    private static func isValidDNSHost(_ host: String) -> Bool {
        let name = host.hasSuffix(".") ? host.dropLast() : host[...]
        guard !name.isEmpty, name.utf8.count <= 253 else { return false }

        return name.split(separator: ".", omittingEmptySubsequences: false).allSatisfy { label in
            guard
                !label.isEmpty,
                label.utf8.count <= 63,
                label.first != "-",
                label.last != "-"
            else {
                return false
            }

            return label.allSatisfy { character in
                character.isASCII
                    && (character.isLetter || character.isNumber || character == "-")
            }
        }
    }
}
