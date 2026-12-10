import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/scan/qr_payload.dart';

void main() {
  test('http and https links are web links', () {
    expect(classifyQrPayload('https://example.com/login'), QrKind.webLink);
    expect(classifyQrPayload('HTTP://Example.com'), QrKind.webLink);
  });

  test('domain without scheme is treated as a web link', () {
    expect(classifyQrPayload('example.com/pay'), QrKind.webLink);
  });

  test('UPI payment codes are payment', () {
    expect(classifyQrPayload('upi://pay?pa=shop@bank&pn=Shop'), QrKind.payment);
    expect(classifyQrPayload('UPI://pay?pa=a@b'), QrKind.payment);
  });

  test('non web payloads are other', () {
    expect(classifyQrPayload('WIFI:S:home;T:WPA;P:secret;;'), QrKind.other);
    expect(classifyQrPayload('tel:+911234567890'), QrKind.other);
    expect(classifyQrPayload('mailto:a@b.com'), QrKind.other);
    expect(classifyQrPayload('ftp://example.com/file'), QrKind.other);
    expect(classifyQrPayload('hello world'), QrKind.other);
    expect(classifyQrPayload('justtext'), QrKind.other);
    expect(classifyQrPayload(''), QrKind.other);
  });

  test('payload with spaces or too long is other', () {
    expect(classifyQrPayload('https://exa mple.com'), QrKind.other);
    expect(classifyQrPayload('https://example.com/${'a' * 2100}'), QrKind.other);
  });
}
