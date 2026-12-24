import 'package:url_launcher/url_launcher.dart';
import '../../data/models/customer.dart';

/// Returns only ASCII digits from [input].
String digitsOnly(String input) => input.replaceAll(RegExp(r'\D'), '');

/// Returns the trailing 10 digits of [input] (or all digits if shorter).
String last10Digits(String input) {
  final d = digitsOnly(input);
  return d.length >= 10 ? d.substring(d.length - 10) : d;
}

/// Launches the native phone dialer for [phone].
Future<void> callPhone(String phone) async {
  try {
    await launchUrl(Uri.parse('tel:$phone'));
  } catch (_) {}
}

/// Opens WhatsApp chat for [phone], prepending `91` for 10-digit numbers.
Future<void> openWhatsApp(String phone) async {
  final digits = digitsOnly(phone);
  if (digits.isEmpty) return;
  final normalized = digits.length == 10 ? '91$digits' : digits;
  try {
    await launchUrl(
      Uri.parse('https://wa.me/$normalized'),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {}
}

/// Opens Google Maps pinned at ([lat], [lng]).
Future<void> openMapLocation(double lat, double lng) async {
  try {
    await launchUrl(Uri.parse('https://www.google.com/maps?q=$lat,$lng'));
  } catch (_) {}
}

/// Finds an existing customer whose primary or alternate phone matches
/// [rawPhone] (comparing the last 10 digits), excluding [excludeCustomerId].
Customer? findLinkedCustomerByPhone(
  List<Customer> customers,
  String rawPhone, {
  String? excludeCustomerId,
}) {
  final digits = digitsOnly(rawPhone);
  if (digits.length < 10) return null;
  final target = digits.substring(digits.length - 10);

  for (final c in customers) {
    if (excludeCustomerId != null && c.id == excludeCustomerId) continue;
    if (last10Digits(c.phone) == target) return c;
    final alt = c.alternatePhone;
    if (alt != null && alt.isNotEmpty && last10Digits(alt) == target) {
      return c;
    }
  }
  return null;
}
