import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/reports/report_service.dart';

void main() {
  test('normal scan id gives a short pdf name', () {
    expect(
      reportFileName('0123456789abcdef0123456789abcdef'),
      'scan-report-01234567.pdf',
    );
  });

  test('path tricks are removed from the file name', () {
    final name = reportFileName('../../etc/passwd');
    expect(name.contains('/'), isFalse);
    expect(name.contains('..'), isFalse);
    expect(name.startsWith('scan-report-'), isTrue);
    expect(name.endsWith('.pdf'), isTrue);
  });

  test('short or empty ids still give a valid name', () {
    expect(reportFileName('abc'), 'scan-report-abc.pdf');
    expect(reportFileName('///'), 'scan-report.pdf');
  });

  test('isPdfBytes checks PDF magic header', () {
    expect(isPdfBytes('%PDF-1.4\n...'.codeUnits), isTrue);
    expect(isPdfBytes('<html>error</html>'.codeUnits), isFalse);
    expect(isPdfBytes(const []), isFalse);
  });
}
