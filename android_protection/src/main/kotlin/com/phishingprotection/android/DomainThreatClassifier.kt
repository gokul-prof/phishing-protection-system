package com.phishingprotection.android

import java.util.Locale

enum class DomainVerdict {
    ALLOWED,
    SUSPICIOUS,
    BLOCKED,
}

data class DomainClassification(
    val domain: String,
    val verdict: DomainVerdict,
    val reason: String,
)

/**
 * Classifies queried DNS domains locally using:
 * 1) Exact allowlist / safe infrastructure bypass
 * 2) Synced & baseline local phishing blocklist (exact or subdomain match)
 * 3) Domain-name heuristics (brand+lure lookalikes, excessive hyphens/subdomains, punycode lures)
 *
 * Operates strictly on domain names — never inspects URL paths, queries, or HTTPS content.
 */
object DomainThreatClassifier {
    val CORE_SAFE_HOSTS: Set<String> = setOf(
        "localhost",
        "connectivitycheck.gstatic.com",
        "clients3.google.com",
        "www.gstatic.com",
        "gstatic.com",
        "dns.google",
        "one.one.one.one",
        "cloudflare-dns.com",
        "google.com",
        "www.google.com",
        "googleapis.com",
        "googleusercontent.com",
        "googlevideo.com",
        "googleadservices.com",
        "googlesyndication.com",
        "googletagmanager.com",
        "google-analytics.com",
        "apple.com",
        "www.apple.com",
        "icloud.com",
        "icloud-content.com",
        "apple-dns.net",
        "mzstatic.com",
        "cdn-apple.com",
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
        "xiaomi.com",
        "miui.com",
    )

    val DEFAULT_TEST_BLOCKED_HOSTS: Set<String> = setOf(
        "phishing-test.invalid",
        "demo-phishing-site.invalid",
    )

    private val BRAND_ROOTS: Map<String, Set<String>> = mapOf(
        "paypal" to setOf("paypal.com", "paypal.me"),
        "google" to setOf(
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
        ),
        "microsoft" to setOf("microsoft.com", "live.com", "outlook.com", "office.com", "azure.com", "azureedge.net"),
        "apple" to setOf("apple.com", "icloud.com", "icloud-content.com", "apple-dns.net", "mzstatic.com", "cdn-apple.com"),
        "amazon" to setOf("amazon.com", "amazon.in", "aws.amazon.com", "amazonaws.com", "amazonses.com", "cloudfront.net"),
        "sbi" to setOf("sbi.co.in", "onlinesbi.sbi", "sbi.bank.in"),
        "hdfc" to setOf("hdfcbank.com"),
        "icici" to setOf("icicibank.com"),
        "whatsapp" to setOf("whatsapp.com", "whatsapp.net"),
        "instagram" to setOf("instagram.com", "cdninstagram.com"),
        "facebook" to setOf("facebook.com", "fb.com", "fbcdn.net", "fbsbx.com"),
        "netflix" to setOf("netflix.com", "nflxext.com", "nflxvideo.net"),
        "phonepe" to setOf("phonepe.com"),
        "paytm" to setOf("paytm.com", "paytmbank.com"),
    )

    private val RISKY_TLDS = setOf(
        "xyz", "top", "buzz", "pw", "click", "tk", "ml", "cf", "ga", "gq", "work",
    )

    private val LURE_KEYWORDS = setOf(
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
    )

    fun normalizeHost(raw: String): String =
        raw.trim().lowercase(Locale.ROOT).trimEnd('.')

    fun classify(
        rawDomain: String,
        blockedHosts: Set<String>,
        allowlistedHosts: Set<String>,
    ): DomainClassification {
        val host = normalizeHost(rawDomain)
        if (host.isEmpty() || !host.contains('.')) {
            return DomainClassification(host, DomainVerdict.ALLOWED, "Non-public or local host")
        }
        if (host.endsWith(".arpa") || host.endsWith(".local") || host.endsWith(".lan")) {
            return DomainClassification(host, DomainVerdict.ALLOWED, "Local network DNS lookup")
        }

        // Exact match on safe/admin-approved allowlist first
        if (host in CORE_SAFE_HOSTS || host in allowlistedHosts) {
            return DomainClassification(host, DomainVerdict.ALLOWED, "Allowlisted domain")
        }

        // Exact or subdomain match on local threat blocklist
        if (matchesHostOrSubdomain(host, blockedHosts) ||
            matchesHostOrSubdomain(host, DEFAULT_TEST_BLOCKED_HOSTS)
        ) {
            return DomainClassification(host, DomainVerdict.BLOCKED, "Matched phishing threat blocklist")
        }

        // Suspicious domain heuristics
        val heuristicReason = detectSuspiciousPattern(host)
        if (heuristicReason != null) {
            return DomainClassification(host, DomainVerdict.SUSPICIOUS, heuristicReason)
        }

        return DomainClassification(host, DomainVerdict.ALLOWED, "No domain warning signs")
    }

    internal fun matchesHostOrSubdomain(host: String, candidates: Set<String>): Boolean {
        if (host in candidates) return true
        var dotIndex = host.indexOf('.')
        while (dotIndex != -1) {
            val parent = host.substring(dotIndex + 1)
            if (parent.contains('.') && parent in candidates) {
                return true
            }
            dotIndex = host.indexOf('.', dotIndex + 1)
        }
        return false
    }

    private fun detectSuspiciousPattern(host: String): String? {
        val labels = host.split('.').filter { it.isNotEmpty() }
        if (labels.size < 2) return null

        val tokens = host.split('.', '-').filter { it.isNotEmpty() }
        val hasLure = tokens.any { it in LURE_KEYWORDS }
        val hasPunycode = labels.any { it.startsWith("xn--") }

        for ((brand, officialRoots) in BRAND_ROOTS) {
            val containsBrand = tokens.any { token ->
                token == brand || (brand.length >= 5 && token.startsWith(brand))
            }
            if (containsBrand && !matchesHostOrSubdomain(host, officialRoots)) {
                if (hasLure || hasPunycode) {
                    return "Possible brand impersonation domain ($brand)"
                }
            }
        }

        val hyphenCount = host.count { it == '-' }
        if (hyphenCount >= 3 && hasLure) {
            return "Suspicious hyphenated security domain"
        }

        val tld = labels.last()
        if (tld in RISKY_TLDS && (hasLure || hyphenCount >= 1 || labels.size >= 3)) {
            return "High-risk TLD (.$tld) with suspicious domain structure"
        }

        if (labels.size >= 5 && hasLure) {
            return "Excessive subdomains with login/security keywords"
        }

        if (hasPunycode && hasLure) {
            return "Punycode domain with security keywords"
        }

        return null
    }
}
