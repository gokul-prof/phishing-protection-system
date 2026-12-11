import '../../shared/time_format.dart';

class AlertItem {
  const AlertItem({
    required this.id,
    required this.scanId,
    required this.severity,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final String scanId;
  final String severity; // high / medium
  final String title;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  /// Server message "HOST looks ..." format-la varum. Host-a edukkum (translate panna).
  String? get host => RegExp(r'^(\S+) looks ').firstMatch(message)?.group(1);

  AlertItem copyWith({bool? isRead}) => AlertItem(
        id: id,
        scanId: scanId,
        severity: severity,
        title: title,
        message: message,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
      );

  factory AlertItem.fromJson(Map<String, dynamic> json) => AlertItem(
        id: json['id'] as int,
        scanId: json['scan_id'] as String,
        severity: json['severity'] as String,
        title: json['title'] as String,
        message: json['message'] as String,
        isRead: json['is_read'] as bool,
        createdAt: parseServerTime(json['created_at'] as String),
      );
}
