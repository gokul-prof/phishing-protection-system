enum Verdict { legitimate, suspicious, phishing }

Verdict parseVerdict(String value) {
  // Theriyaadha value vandha safe-aa 'suspicious' nu eduthukkum
  return Verdict.values.firstWhere(
    (v) => v.name == value,
    orElse: () => Verdict.suspicious,
  );
}

class DetectResult {
  const DetectResult({
    required this.url,
    required this.host,
    required this.verdict,
    required this.riskScore,
    required this.reason,
    required this.modelName,
    required this.disclaimer,
    required this.scanId,
  });

  final String url;
  final String host;
  final Verdict verdict;
  final double? riskScore;
  final String reason;
  final String modelName;
  final String disclaimer;
  final String? scanId;

  factory DetectResult.fromJson(Map<String, dynamic> json) => DetectResult(
        url: json['url'] as String,
        host: json['host'] as String,
        verdict: parseVerdict(json['verdict'] as String),
        riskScore: (json['risk_score'] as num?)?.toDouble(),
        reason: json['reason'] as String,
        modelName: json['model_name'] as String,
        disclaimer: json['disclaimer'] as String,
        scanId: json['scan_id'] as String?,
      );
}
