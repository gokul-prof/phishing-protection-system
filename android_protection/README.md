# Android Automatic Background Protection (Phase 7)

This module (`android_protection/`) provides user-consented, DNS-level phishing protection on Android using Kotlin `VpnService`.

## Architecture & Module Structure
- `build.gradle.kts` — Android Library (`com.phishingprotection.android`, `minSdk 24`, `compileSdk 36`) included by `mobile_app/android`.
- `src/main/AndroidManifest.xml` — Declares `BIND_VPN_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE`, `POST_NOTIFICATIONS`, and `PhishingVpnService`.
- `IpUdpPacket.kt` — IPv4 + UDP packet parsing and checksummed reply serialization.
- `DnsPacketCodec.kt` — RFC 1035 DNS query parser and local `NXDOMAIN` (`RCODE = 3`) response builder.
- `DomainThreatClassifier.kt` — Local allowlist, blocklist, and suspicious-domain matcher.
- `LocalBlocklistStore.kt` — Thread-safe local cache for backend-synced threats (`GET /api/protection/threats`).
- `ProtectionHistoryStore.kt` — On-device protection history (host, action, reason, timestamp only).
- `ProtectionNotifier.kt` — Foreground service notification (`IMPORTANCE_LOW`) + throttled threat alert notifications (`IMPORTANCE_HIGH`).
- `PrivateDnsInspector.kt` — Detects Android Private DNS (DNS-over-TLS) and discovers non-VPN upstream DNS servers.
- `PhishingVpnService.kt` — DNS-only `VpnService` routing only `10.120.0.2/32` through the TUN interface.
- `ProtectionManager.kt` — Host bridge API consumed by Flutter `MainActivity.kt`.

See [ANDROID_PROTECTION_GUIDE.md](../docs/ANDROID_PROTECTION_GUIDE.md) for permissions, platform limitations, compatibility, and real-device testing instructions.
