class ProtectionStatus {
  const ProtectionStatus({
    required this.enabled,
    required this.blockPhishing,
    required this.notifySuspicious,
    required this.deviceCount,
  });

  final bool enabled;
  final bool blockPhishing;
  final bool notifySuspicious;
  final int deviceCount;

  factory ProtectionStatus.fromJson(Map<String, dynamic> json) => ProtectionStatus(
        enabled: json['enabled'] as bool,
        blockPhishing: json['block_phishing'] as bool,
        notifySuspicious: json['notify_suspicious'] as bool,
        deviceCount: json['device_count'] as int,
      );
}

class MyStats {
  const MyStats({
    required this.totalScans,
    required this.legitimate,
    required this.suspicious,
    required this.phishing,
    required this.last7Days,
    required this.unreadAlerts,
  });

  final int totalScans;
  final int legitimate;
  final int suspicious;
  final int phishing;
  final int last7Days;
  final int unreadAlerts;

  factory MyStats.fromJson(Map<String, dynamic> json) {
    final by = json['scans_by_verdict'] as Map<String, dynamic>;
    return MyStats(
      totalScans: json['total_scans'] as int,
      legitimate: (by['legitimate'] as num?)?.toInt() ?? 0,
      suspicious: (by['suspicious'] as num?)?.toInt() ?? 0,
      phishing: (by['phishing'] as num?)?.toInt() ?? 0,
      last7Days: json['scans_last_7_days'] as int,
      unreadAlerts: json['unread_alerts'] as int,
    );
  }
}
