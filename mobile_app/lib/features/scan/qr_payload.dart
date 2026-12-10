enum QrKind { webLink, payment, other }

/// QR-la irukkura text-a classify pannum. Link-a OPEN pannaadhu, text-a mattum paakkum.
QrKind classifyQrPayload(String raw) {
  final value = raw.trim();
  if (value.isEmpty || value.length > 2048) return QrKind.other;

  final lower = value.toLowerCase();

  // India-la romba common: UPI payment QR (upi://pay?...)
  if (lower.startsWith('upi:')) return QrKind.payment;

  const nonWebPrefixes = [
    'wifi:',
    'tel:',
    'mailto:',
    'sms:',
    'smsto:',
    'geo:',
    'begin:',
    'matmsg:',
    'mecard:',
    'bitcoin:',
  ];
  if (nonWebPrefixes.any((p) => lower.startsWith(p))) return QrKind.other;

  if (RegExp(r'\s').hasMatch(value)) return QrKind.other;

  final scheme = RegExp(r'^([a-z][a-z0-9+.-]*)://').firstMatch(lower)?.group(1);
  if (scheme != null) {
    return (scheme == 'http' || scheme == 'https') ? QrKind.webLink : QrKind.other;
  }

  // Scheme illa na (example.com/login), dot irundha link-aa eduthukkum
  return value.contains('.') ? QrKind.webLink : QrKind.other;
}
