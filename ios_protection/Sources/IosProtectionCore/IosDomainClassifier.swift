import Foundation

public enum IosDomainVerdict: String, Codable, Equatable {
    case allowed
    case suspicious
    case blocked
}

public struct IosDomainClassification: Equatable {
    public let domain: String
    public let verdict: IosDomainVerdict
    public let reason: String

    public init(domain: String, verdict: IosDomainVerdict, reason: String) {
        self.domain = domain
        self.verdict = verdict
        self.reason = reason
    }
}

/// Evaluates Safari navigation hostnames locally without intercepting HTTPS payloads or passwords.
public enum IosDomainClassifier {
    public static let coreSafeHosts: Set<String> = [
        "localhost",
        "apple.com",
        "www.apple.com",
        "icloud.com",
        "icloud-content.com",
        "apple-dns.net",
        "mzstatic.com",
        "cdn-apple.com",
        "google.com",
        "www.google.com",
        "googleapis.com",
        "googleusercontent.com",
        "googlevideo.com",
        "googleadservices.com",
        "googlesyndication.com",
        "googletagmanager.com",
        "google-analytics.com",
        "gstatic.com",
        "microsoft.com",
        "www.microsoft.com",
        "github.com",
        "amazon.com",
        "www.amazon.com",
        "amazonses.com",
        "cloudfront.net",
        "paypal.com",
        "www.paypal.com",
        "sbi.co.in",
        "onlinesbi.sbi",
        "hdfcbank.com",
        "www.hdfcbank.com",
        "icicibank.com",
        "www.icicibank.com",
        "whatsapp.com",
        "whatsapp.net",
        "instagram.com",
        "facebook.com",
        "fbcdn.net",
        "fbsbx.com",
        "netflix.com",
    ]

    public static let defaultTestBlockedHosts: Set<String> = [
        "phishing-test.invalid",
        "demo-phishing-site.invalid",
    ]

    private static let brandRoots: [String: Set<String>] = [
        "paypal": ["paypal.com", "paypal.me"],
        "google": [
            "google.com",
            "google.co.in",
            "googleapis.com",
            "googleusercontent.com",
            "googlevideo.com",
            "googleadservices.com",
            "googlesyndication.com",
            "googletagmanager.com",
            "google-analytics.com",
            "gstatic.com",
            "youtube.com",
            "gmail.com",
            "1e100.net",
        ],
        "microsoft": ["microsoft.com", "live.com", "outlook.com", "office.com", "azure.com", "azureedge.net"],
        "apple": ["apple.com", "icloud.com", "icloud-content.com", "apple-dns.net", "mzstatic.com", "cdn-apple.com"],
        "amazon": ["amazon.com", "amazon.in", "aws.amazon.com", "amazonaws.com", "amazonses.com", "cloudfront.net"],
        "sbi": ["sbi.co.in", "onlinesbi.sbi", "sbi.bank.in"],
        "hdfc": ["hdfcbank.com"],
        "icici": ["icicibank.com"],
        "whatsapp": ["whatsapp.com", "whatsapp.net"],
        "instagram": ["instagram.com", "cdninstagram.com"],
        "facebook": ["facebook.com", "fb.com", "fbcdn.net", "fbsbx.com"],
        "netflix": ["netflix.com", "nflxext.com", "nflxvideo.net"],
    ]

    private static let lureKeywords: Set<String> = [
        "login",
        "signin",
        "verify",
        "verification",
        "secure",
        "security",
        "update",
        "account",
        "banking",
        "wallet",
        "kyc",
        "password",
        "recover",
        "confirm",
        "suspend",
        "alert",
    ]

    public static func normalizeHost(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while cleaned.hasSuffix(".") {
            cleaned.removeLast()
        }
        return cleaned
    }

    public static func classify(
        rawDomain: String,
        blockedHosts: Set<String>,
        allowlistedHosts: Set<String>
    ) -> IosDomainClassification {
        let host = normalizeHost(rawDomain)
        guard !host.isEmpty, host.contains(".") else {
            return IosDomainClassification(domain: host, verdict: .allowed, reason: "Local or non-public host")
        }
        if host.hasSuffix(".local") || host.hasSuffix(".arpa") || host.hasSuffix(".lan") {
            return IosDomainClassification(domain: host, verdict: .allowed, reason: "Local network host")
        }

        if coreSafeHosts.contains(host) || allowlistedHosts.contains(host) {
            return IosDomainClassification(domain: host, verdict: .allowed, reason: "Allowlisted domain")
        }

        if matchesHostOrSubdomain(host, candidates: blockedHosts) ||
            matchesHostOrSubdomain(host, candidates: defaultTestBlockedHosts) {
            return IosDomainClassification(domain: host, verdict: .blocked, reason: "Matched phishing threat blocklist")
        }

        if let reason = detectSuspiciousPattern(host) {
            return IosDomainClassification(domain: host, verdict: .suspicious, reason: reason)
        }

        return IosDomainClassification(domain: host, verdict: .allowed, reason: "No domain warning signs")
    }

    public static func matchesHostOrSubdomain(_ host: String, candidates: Set<String>) -> Bool {
        if candidates.contains(host) { return true }
        var searchStart = host.startIndex
        while let dotIndex = host[searchStart...].firstIndex(of: ".") {
            let nextIndex = host.index(after: dotIndex)
            let parent = String(host[nextIndex...])
            if parent.contains("."), candidates.contains(parent) {
                return true
            }
            searchStart = nextIndex
        }
        return false
    }

    private static func detectSuspiciousPattern(_ host: String) -> String? {
        let labels = host.split(separator: ".").map(String.init).filter { !$0.isEmpty }
        guard labels.count >= 2 else { return nil }

        let tokens = host.split { $0 == "." || $0 == "-" }.map(String.init).filter { !$0.isEmpty }
        let hasLure = tokens.contains { lureKeywords.contains($0) }
        let hasPunycode = labels.contains { $0.hasPrefix("xn--") }

        for (brand, officialRoots) in brandRoots {
            let containsBrand = tokens.contains { token in
                token == brand || (brand.count >= 5 && token.hasPrefix(brand))
            }
            if containsBrand, !matchesHostOrSubdomain(host, candidates: officialRoots) {
                if hasLure || hasPunycode {
                    return "Possible brand impersonation domain (\(brand))"
                }
            }
        }

        let hyphenCount = host.filter { $0 == "-" }.count
        if hyphenCount >= 3, hasLure {
            return "Suspicious hyphenated security domain"
        }

        if labels.count >= 5, hasLure {
            return "Excessive subdomains with login/security keywords"
        }

        if hasPunycode, hasLure {
            return "Punycode domain with security keywords"
        }

        return nil
    }
}
