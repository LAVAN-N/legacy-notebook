import 'package:intl/intl.dart';

final NumberFormat _rupeeFormatter = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

/// Format an integer rupee amount with ₹ prefix and en_IN grouping.
/// Example: rupees(1200000) → "₹12,00,000"
String rupees(int amount) {
  return _rupeeFormatter.format(amount);
}

/// Format DateTime as short date.
/// Example: dateShort(DateTime(2026, 7, 9)) → "09 Jul"
String dateShort(DateTime date) {
  return DateFormat('dd MMM').format(date.toLocal());
}

/// Format DateTime as full date with weekday.
/// Example: dateFull(DateTime(2026, 7, 9)) → "Wednesday, 09 Jul"
String dateFull(DateTime date) {
  return DateFormat('EEEE, dd MMM').format(date.toLocal());
}

/// Format DateTime as date with year.
/// Example: dateWithYear(DateTime(2025, 12, 27)) → "Sat · 27 Dec 2025"
String dateWithYear(DateTime date) {
  return DateFormat('E · dd MMM yyyy').format(date.toLocal());
}

/// Format DateTime as time.
/// Example: timeShort(DateTime(..., 9, 15)) → "09:15 AM"
String timeShort(DateTime date) {
  return DateFormat('hh:mm a').format(date.toLocal());
}

/// Relative time from now.
/// Example: relativeTime(now.subtract(Duration(hours: 2))) → "2 h ago"
String relativeTime(DateTime date) {
  final now = DateTime.now();
  final diff = now.difference(date.toLocal());

  if (diff.isNegative) {
    return diff.inSeconds > -60 ? 'Just now' : dateShort(date);
  }
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays < 7) return '${diff.inDays} d ago';
  if (diff.inDays < 30) return '${diff.inDays ~/ 7} w ago';
  if (diff.inDays < 365) return '${diff.inDays ~/ 30} mo ago';
  return '${diff.inDays ~/ 365} y ago';
}

/// Get time-of-day greeting.
String greeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

/// Get current weekday name.
String currentWeekdayName() {
  return DateFormat('EEEE').format(DateTime.now());
}

/// Check if a date is today.
bool isToday(DateTime date) {
  final local = date.toLocal();
  final now = DateTime.now();
  return local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
}

/// Check if a date is yesterday.
bool isYesterday(DateTime date) {
  final local = date.toLocal();
  final yesterday = DateTime.now().subtract(const Duration(days: 1));
  return local.year == yesterday.year &&
      local.month == yesterday.month &&
      local.day == yesterday.day;
}

/// Get a friendly day label for timeline grouping.
String dayLabel(DateTime date) {
  final local = date.toLocal();
  if (isToday(local)) return 'Today · ${dateShort(local)}';
  if (isYesterday(local)) return 'Yesterday · ${dateShort(local)}';

  final now = DateTime.now();
  if (local.year != now.year) return dateWithYear(local);

  return '${DateFormat('E').format(local)} · ${dateShort(local)}';
}
