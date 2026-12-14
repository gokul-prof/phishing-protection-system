import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/network/api_client.dart';

/// scan_id-la irundhu safe file name. Letters/numbers mattum (path tricks illa).
String reportFileName(String scanId) {
  final safe = scanId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
  if (safe.isEmpty) return 'scan-report.pdf';
  final short = safe.length >= 8 ? safe.substring(0, 8) : safe;
  return 'scan-report-$short.pdf';
}

bool isPdfBytes(List<int> bytes) {
  // Valid PDF files start with "%PDF-" (37, 80, 68, 70, 45)
  return bytes.length >= 5 &&
      bytes[0] == 0x25 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x44 &&
      bytes[3] == 0x46 &&
      bytes[4] == 0x2D;
}

class ReportService {
  ReportService(this._api);

  final ApiClient _api;

  /// PDF-a backend-la irundhu download panni temp folder-la save pannum.
  Future<File> downloadScanReport(String scanId) async {
    final bytes = await _api.getBytes('/api/reports/pdf/$scanId');
    if (!isPdfBytes(bytes)) {
      throw ApiException(AppStrings.current.reportInvalidPdf);
    }
    final dir = await getTemporaryDirectory();
    await _cleanOldReports(dir);
    final file = File('${dir.path}${Platform.pathSeparator}${reportFileName(scanId)}');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Munnaadi download panna report PDFs-a delete pannum (share panna apram app vera
  /// app-oda file-a padikka time kodukkanum, adhunaala immediate-aa delete pannala).
  Future<void> _cleanOldReports(Directory dir) async {
    try {
      await for (final entity in dir.list()) {
        final name = entity.uri.pathSegments.isEmpty ? '' : entity.uri.pathSegments.last;
        if (entity is File && name.startsWith('scan-report-') && name.endsWith('.pdf')) {
          await entity.delete();
        }
      }
    } on FileSystemException {
      // cleanup fail aanaalum download continue aagattum
    }
  }
}
