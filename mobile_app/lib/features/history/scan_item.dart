import '../../shared/time_format.dart';
import '../scan/detect_result.dart';

class ScanItem {
  const ScanItem({
    required this.scanId,
    required this.url,
    required this.host,
    required this.verdict,
    required this.riskScore,
    required this.reason,
    required this.createdAt,
  });

  final String scanId;
  final String url;
  final String host;
  final Verdict verdict;
  final double? riskScore;
  final String reason;
  final DateTime createdAt;

  factory ScanItem.fromJson(Map<String, dynamic> json) => ScanItem(
        scanId: json['scan_id'] as String,
        url: json['url'] as String,
        host: json['host'] as String,
        verdict: parseVerdict(json['verdict'] as String),
        riskScore: (json['risk_score'] as num?)?.toDouble(),
        reason: json['reason'] as String,
        createdAt: parseServerTime(json['created_at'] as String),
      );
}
