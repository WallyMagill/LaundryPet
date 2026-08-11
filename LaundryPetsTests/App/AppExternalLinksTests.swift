import Foundation
import Testing
@testable import LaundryPets

@Suite("External release links")
struct AppExternalLinksTests {
    @Test("Valid HTTPS links are trimmed and preserved independently")
    func parsesValidHTTPSLinks() throws {
        let privacyURL = try #require(URL(
            string: "https://example.com/legal/privacy?source=settings#collection"
        ))
        let supportURL = try #require(URL(
            string: "https://support.example.com/laundry-pets"
        ))
        let links = AppExternalLinks(infoDictionary: [
            AppExternalLinks.privacyPolicyInfoKey: "  \(privacyURL.absoluteString)\n",
            AppExternalLinks.supportInfoKey: supportURL.absoluteString
        ])

        #expect(links.privacyPolicyURL == privacyURL)
        #expect(links.supportURL == supportURL)

        let onlySupport = AppExternalLinks(infoDictionary: [
            AppExternalLinks.privacyPolicyInfoKey: "http://example.com/privacy",
            AppExternalLinks.supportInfoKey: supportURL.absoluteString
        ])
        #expect(onlySupport.privacyPolicyURL == nil)
        #expect(onlySupport.supportURL == supportURL)

        let validHosts = [
            "https://privacy.example.invalid/laundry-pets",
            "https://127.0.0.1/privacy",
            "https://[2001:db8::1]/privacy",
            "https://[fe80::1%25en0]/privacy",
            "https://例え.テスト/privacy",
            "https://xn--r8jz45g.xn--zckzah/privacy"
        ]
        for value in validHosts {
            let configuredURL = try #require(URL(string: value))
            let configuredLinks = AppExternalLinks(
                privacyPolicyURL: configuredURL
            )
            #expect(configuredLinks.privacyPolicyURL == configuredURL)
        }
    }

    @Test("Missing, malformed, or unsafe configured values are rejected")
    func rejectsInvalidConfiguredValues() {
        let invalidStrings = [
            "",
            "  \n",
            "privacy",
            "/legal/privacy",
            "example.com/privacy",
            "http://example.com/privacy",
            "ftp://example.com/privacy",
            "https:///privacy",
            "https://",
            "https://user@example.com/privacy",
            "https://user:secret@example.com/privacy",
            "https://exa mple.com/privacy",
            "https://example%2F.com/privacy",
            "https://example%0A.com/privacy",
            "https://example%0D.com/privacy",
            "https://example%09.com/privacy",
            "https://example%00.com/privacy",
            "https://example%3F.com/privacy",
            "https://example%23.com/privacy",
            "https://example%40.com/privacy",
            "https://example%5C.com/privacy",
            "https://example%20.com/privacy",
            "https://bad_host.example/privacy",
            "https://-leading.example/privacy",
            "https://trailing-.example/privacy",
            "https://example..com/privacy",
            "https://999.999.999.999/privacy",
            "https://[2001:::1]/privacy",
            "https://[not:ipv6]/privacy",
            "https://example.com:0/privacy",
            "https://example.com:65536/privacy",
            "https://example.com:999999999999999999999999/privacy"
        ]

        for value in invalidStrings {
            let links = AppExternalLinks(infoDictionary: [
                AppExternalLinks.privacyPolicyInfoKey: value
            ])
            #expect(links.privacyPolicyURL == nil)
            #expect(links.supportURL == nil)
        }

        let nonStringValues: [Any] = [
            42,
            true,
            URL(string: "https://example.com/privacy") as Any
        ]
        for value in nonStringValues {
            let links = AppExternalLinks(infoDictionary: [
                AppExternalLinks.supportInfoKey: value
            ])
            #expect(links.privacyPolicyURL == nil)
            #expect(links.supportURL == nil)
        }

        #expect(AppExternalLinks(infoDictionary: [:]) == AppExternalLinks())
    }

    @Test("Direct URL construction enforces the same HTTPS invariant")
    func directInitializerRejectsUnsafeURLs() throws {
        let validURL = try #require(URL(string: "https://example.com/privacy"))
        let httpURL = try #require(URL(string: "http://example.com/privacy"))
        let relativeURL = try #require(URL(string: "/privacy"))
        let credentialURL = try #require(URL(
            string: "https://user:secret@example.com/privacy"
        ))

        let validLinks = AppExternalLinks(
            privacyPolicyURL: validURL,
            supportURL: validURL
        )
        #expect(validLinks.privacyPolicyURL == validURL)
        #expect(validLinks.supportURL == validURL)

        let unsafeLinks = AppExternalLinks(
            privacyPolicyURL: httpURL,
            supportURL: credentialURL
        )
        #expect(unsafeLinks.privacyPolicyURL == nil)
        #expect(unsafeLinks.supportURL == nil)

        let relativeLinks = AppExternalLinks(privacyPolicyURL: relativeURL)
        #expect(relativeLinks.privacyPolicyURL == nil)
    }
}
