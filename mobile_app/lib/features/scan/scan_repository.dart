import '../../core/network/api_client.dart';
import 'detect_result.dart';

class ScanRepository {
  ScanRepository(this._api);

  final ApiClient _api;

  Future<DetectResult> detect(String url) async {
    final data = await _api.postJson('/api/detect', {'url': url});
    return DetectResult.fromJson(data as Map<String, dynamic>);
  }

  Future<MessageAnalyzeResult> analyzeMessage({
    required String channel,
    required String text,
  }) async {
    final data = await _api.postJson('/api/analyze/message', {
      'channel': channel,
      'text': text,
    });
    return MessageAnalyzeResult.fromJson(data as Map<String, dynamic>);
  }

  Future<void> reportFalsePositive(String scanId, String? comment) async {
    await _api.postJson('/api/false-positives', {
      'scan_id': scanId,
      if (comment != null && comment.isNotEmpty) 'comment': comment,
    });
  }
}
