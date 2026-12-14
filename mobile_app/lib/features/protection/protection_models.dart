enum AndroidVpnState {
  stopped,
  connecting,
  active,
  error;

  static AndroidVpnState parse(String? raw) => switch (raw) {
        'connecting' => AndroidVpnState.connecting,
        'active' => AndroidVpnState.active,
        'error' => AndroidVpnState.error,
        _ => AndroidVpnState.stopped,
      };
}

class AndroidProtectionStatus {
  const AndroidProtectionStatus({
    required this.supported,
    required this.state,
    required this.lastError,
    required this.hasVpnConsent,
    required this.hasNotificationPermission,
    required this.privateDnsActive,
    required this.privateDnsServer,
    required this.blockPhishing,
    required this.notifySuspicious,
    required this.inspectedCount,
    required this.blockedCount,
    required this.warnedCount,
    required this.blocklistCount,
    required this.lastSyncMs,
  });

  factory AndroidProtectionStatus.unsupported() => const AndroidProtectionStatus(
        supported: false,
        state: AndroidVpnState.stopped,
        lastError: null,
        hasVpnConsent: false,
        hasNotificationPermission: true,
        privateDnsActive: false,
        privateDnsServer: null,
        blockPhishing: true,
        notifySuspicious: true,
        inspectedCount: 0,
        blockedCount: 0,
        warnedCount: 0,
        blocklistCount: 0,
        lastSyncMs: 0,
      );

  factory AndroidProtectionStatus.fromMap(Map<Object?, Object?> map) =>
      AndroidProtectionStatus(
        supported: (map['supported'] as bool?) ?? false,
        state: AndroidVpnState.parse(map['state'] as String?),
        lastError: map['lastError'] as String?,
        hasVpnConsent: (map['hasVpnConsent'] as bool?) ?? false,
        hasNotificationPermission: (map['hasNotificationPermission'] as bool?) ?? true,
        privateDnsActive: (map['privateDnsActive'] as bool?) ?? false,
        privateDnsServer: map['privateDnsServer'] as String?,
        blockPhishing: (map['blockPhishing'] as bool?) ?? true,
        notifySuspicious: (map['notifySuspicious'] as bool?) ?? true,
        inspectedCount: (map['inspectedCount'] as num?)?.toInt() ?? 0,
        blockedCount: (map['blockedCount'] as num?)?.toInt() ?? 0,
        warnedCount: (map['warnedCount'] as num?)?.toInt() ?? 0,
        blocklistCount: (map['blocklistCount'] as num?)?.toInt() ?? 0,
        lastSyncMs: (map['lastSyncMs'] as num?)?.toInt() ?? 0,
      );

  final bool supported;
  final AndroidVpnState state;
  final String? lastError;
  final bool hasVpnConsent;
  final bool hasNotificationPermission;
  final bool privateDnsActive;
  final String? privateDnsServer;
  final bool blockPhishing;
  final bool notifySuspicious;
  final int inspectedCount;
  final int blockedCount;
  final int warnedCount;
  final int blocklistCount;
  final int lastSyncMs;

  bool get isActive => state == AndroidVpnState.active;
  bool get isConnecting => state == AndroidVpnState.connecting;
}

class IosProtectionStatus {
  const IosProtectionStatus({
    required this.supported,
    required this.enabled,
    required this.contentBlockerEnabled,
    required this.hasNotificationPermission,
    required this.blockPhishing,
    required this.notifySuspicious,
    required this.inspectedCount,
    required this.blockedCount,
    required this.warnedCount,
    required this.blocklistCount,
    required this.lastSyncMs,
  });

  factory IosProtectionStatus.unsupported() => const IosProtectionStatus(
        supported: false,
        enabled: false,
        contentBlockerEnabled: false,
        hasNotificationPermission: true,
        blockPhishing: true,
        notifySuspicious: true,
        inspectedCount: 0,
        blockedCount: 0,
        warnedCount: 0,
        blocklistCount: 0,
        lastSyncMs: 0,
      );

  factory IosProtectionStatus.fromMap(Map<Object?, Object?> map) => IosProtectionStatus(
        supported: (map['supported'] as bool?) ?? false,
        enabled: (map['enabled'] as bool?) ?? false,
        contentBlockerEnabled: (map['contentBlockerEnabled'] as bool?) ?? false,
        hasNotificationPermission: (map['hasNotificationPermission'] as bool?) ?? true,
        blockPhishing: (map['blockPhishing'] as bool?) ?? true,
        notifySuspicious: (map['notifySuspicious'] as bool?) ?? true,
        inspectedCount: (map['inspectedCount'] as num?)?.toInt() ?? 0,
        blockedCount: (map['blockedCount'] as num?)?.toInt() ?? 0,
        warnedCount: (map['warnedCount'] as num?)?.toInt() ?? 0,
        blocklistCount: (map['blocklistCount'] as num?)?.toInt() ?? 0,
        lastSyncMs: (map['lastSyncMs'] as num?)?.toInt() ?? 0,
      );

  final bool supported;
  final bool enabled;
  final bool contentBlockerEnabled;
  final bool hasNotificationPermission;
  final bool blockPhishing;
  final bool notifySuspicious;
  final int inspectedCount;
  final int blockedCount;
  final int warnedCount;
  final int blocklistCount;
  final int lastSyncMs;
}

class ProtectionHistoryEvent {
  const ProtectionHistoryEvent({
    required this.domain,
    required this.action,
    required this.reason,
    required this.timestamp,
  });

  factory ProtectionHistoryEvent.fromMap(Map<Object?, Object?> map) {
    final ms = (map['timestampMs'] as num?)?.toInt() ?? 0;
    return ProtectionHistoryEvent(
      domain: (map['domain'] as String?) ?? '',
      action: (map['action'] as String?) ?? 'warned',
      reason: (map['reason'] as String?) ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }

  final String domain;
  final String action; // 'blocked' | 'warned'
  final String reason;
  final DateTime timestamp;

  bool get isBlocked => action == 'blocked';
}

class ThreatSyncData {
  const ThreatSyncData({
    required this.blockedHosts,
    required this.allowlistedHosts,
    required this.count,
  });

  factory ThreatSyncData.fromJson(Map<String, dynamic> json) => ThreatSyncData(
        blockedHosts: List<String>.from(json['blocked_hosts'] as List? ?? const []),
        allowlistedHosts: List<String>.from(json['allowlisted_hosts'] as List? ?? const []),
        count: (json['count'] as num?)?.toInt() ?? 0,
      );

  final List<String> blockedHosts;
  final List<String> allowlistedHosts;
  final int count;
}
