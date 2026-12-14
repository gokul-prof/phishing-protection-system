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
    this.isDuplicate = false,
  });

  final String url;
  final String host;
  final Verdict verdict;
  final double? riskScore;
  final String reason;
  final String modelName;
  final String disclaimer;
  final String? scanId;
  final bool isDuplicate;

  factory DetectResult.fromJson(Map<String, dynamic> json) => DetectResult(
        url: json['url'] as String,
        host: json['host'] as String,
        verdict: parseVerdict(json['verdict'] as String),
        riskScore: (json['risk_score'] as num?)?.toDouble(),
        reason: json['reason'] as String,
        modelName: json['model_name'] as String,
        disclaimer: json['disclaimer'] as String,
        scanId: json['scan_id'] as String?,
        isDuplicate: (json['is_duplicate'] as bool?) ?? false,
      );
}

class MessageLinkVerdict {
  const MessageLinkVerdict({
    required this.url,
    required this.host,
    required this.verdict,
    required this.reason,
    this.riskScore,
    this.isDuplicate = false,
  });

  final String url;
  final String? host;
  final Verdict? verdict;
  final double? riskScore;
  final String reason;
  final bool isDuplicate;

  factory MessageLinkVerdict.fromJson(Map<String, dynamic> json) =>
      MessageLinkVerdict(
        url: json['url'] as String,
        host: json['host'] as String?,
        verdict: json['verdict'] != null
            ? parseVerdict(json['verdict'] as String)
            : null,
        riskScore: (json['risk_score'] as num?)?.toDouble(),
        reason: (json['error'] ?? json['reason'] ?? '') as String,
        isDuplicate: (json['is_duplicate'] as bool?) ?? false,
      );
}

class MessageAnalyzeResult {
  const MessageAnalyzeResult({
    required this.channel,
    required this.extractedUrlsCount,
    required this.overallVerdict,
    required this.emergencyAlert,
    required this.cues,
    required this.links,
    required this.safetyExplanation,
    this.voiceAlertText,
  });

  final String channel;
  final int extractedUrlsCount;
  final Verdict overallVerdict;
  final bool emergencyAlert;
  final List<String> cues;
  final List<MessageLinkVerdict> links;
  final String safetyExplanation;
  final String? voiceAlertText;

  factory MessageAnalyzeResult.fromJson(Map<String, dynamic> json) =>
      MessageAnalyzeResult(
        channel: json['channel'] as String,
        extractedUrlsCount: json['extracted_urls_count'] as int,
        overallVerdict: parseVerdict(json['overall_verdict'] as String),
        emergencyAlert: (json['emergency_alert'] as bool?) ?? false,
        cues: (json['social_engineering_cues'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        links: (json['links'] as List<dynamic>? ?? const [])
            .map((e) => MessageLinkVerdict.fromJson(e as Map<String, dynamic>))
            .toList(),
        safetyExplanation: json['safety_explanation'] as String,
        voiceAlertText: json['voice_alert_text'] as String?,
      );
}
