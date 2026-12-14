package com.phishingprotection.android

import kotlin.test.Test
import kotlin.test.assertEquals

class DomainThreatClassifierTest {
    @Test
    fun `allows core safe and admin-allowlisted domains`() {
        val blocked = setOf("phish.example", "trusted-bank.example")
        val allowlisted = setOf("trusted-bank.example")

        assertEquals(
            DomainVerdict.ALLOWED,
            DomainThreatClassifier.classify("google.com", blocked, allowlisted).verdict,
        )
        assertEquals(
            DomainVerdict.ALLOWED,
            DomainThreatClassifier.classify("trusted-bank.example", blocked, allowlisted).verdict,
        )
    }

    @Test
    fun `blocks exact and subdomain matches from local blocklist`() {
        val blocked = setOf("evil-phish.example")
        assertEquals(
            DomainVerdict.BLOCKED,
            DomainThreatClassifier.classify("evil-phish.example", blocked, emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.BLOCKED,
            DomainThreatClassifier.classify("login.evil-phish.example", blocked, emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.BLOCKED,
            DomainThreatClassifier.classify("phishing-test.invalid", emptySet(), emptySet()).verdict,
        )
    }

    @Test
    fun `flags brand impersonation and suspicious hyphenated domains without false positives`() {
        assertEquals(
            DomainVerdict.SUSPICIOUS,
            DomainThreatClassifier.classify("paypal-secure-login-verify.xyz", emptySet(), emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.SUSPICIOUS,
            DomainThreatClassifier.classify("sbi-kyc-update.example.com", emptySet(), emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.ALLOWED,
            DomainThreatClassifier.classify("accounts.google.com", emptySet(), emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.ALLOWED,
            DomainThreatClassifier.classify("api.github.com", emptySet(), emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.ALLOWED,
            DomainThreatClassifier.classify("lh3.googleusercontent.com", emptySet(), emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.ALLOWED,
            DomainThreatClassifier.classify("usbinterface-verify.example", emptySet(), emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.SUSPICIOUS,
            DomainThreatClassifier.classify("login-verify.xyz", emptySet(), emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.SUSPICIOUS,
            DomainThreatClassifier.classify("claim-reward.buzz", emptySet(), emptySet()).verdict,
        )
        assertEquals(
            DomainVerdict.SUSPICIOUS,
            DomainThreatClassifier.classify("phonepe-kyc-update.invalid", emptySet(), emptySet()).verdict,
        )
    }
}
