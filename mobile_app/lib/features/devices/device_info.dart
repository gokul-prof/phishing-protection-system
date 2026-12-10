import '../../shared/time_format.dart';

class DeviceInfo {
  const DeviceInfo({
    required this.deviceId,
    required this.name,
    required this.platform,
    required this.registeredAt,
    required this.lastSeenAt,
  });

  final String deviceId;
  final String name;
  final String platform;
  final DateTime registeredAt;
  final DateTime lastSeenAt;

  factory DeviceInfo.fromJson(Map<String, dynamic> json) => DeviceInfo(
        deviceId: json['device_id'] as String,
        name: json['name'] as String,
        platform: json['platform'] as String,
        registeredAt: parseServerTime(json['registered_at'] as String),
        lastSeenAt: parseServerTime(json['last_seen_at'] as String),
      );
}
