import '../core/i18n/app_strings.dart';

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Backend time-a timezone illama anuppum (UTC). Idha UTC-nu treat pannitu local-ku maathum.
DateTime parseServerTime(String value) {
  final hasZone = RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(value);
  return DateTime.parse(hasZone ? value : '${value}Z').toLocal();
}

String timeAgo(DateTime time) {
  final s = AppStrings.current;
  final diff = DateTime.now().difference(time);
  if (diff.inSeconds < 60) return s.justNow;
  if (diff.inMinutes < 60) return s.minAgo(diff.inMinutes);
  if (diff.inHours < 24) return s.hourAgo(diff.inHours);
  if (diff.inDays < 7) return s.dayAgo(diff.inDays);
  return '${time.day} ${_months[time.month - 1]} ${time.year}';
}

String formatDateTime(DateTime time) {
  final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final suffix = time.hour >= 12 ? 'PM' : 'AM';
  return '${time.day} ${_months[time.month - 1]} ${time.year}, $hour12:$minute $suffix';
}
