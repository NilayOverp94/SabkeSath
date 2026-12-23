import 'package:intl/intl.dart';

/// INR formatting from integer paise (`2000 -> "₹20"`, `1995 -> "₹19.95"`).
String formatRupees(int paise, {bool forceDecimals = false}) {
  final isNegative = paise < 0;
  final absPaise = paise.abs();
  final rupees = absPaise / 100.0;
  final hasDecimals = forceDecimals || (absPaise % 100 != 0);
  final formatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: hasDecimals ? 2 : 0,
  );
  return isNegative ? '-${formatter.format(rupees)}' : formatter.format(rupees);
}

String formatExactAmount(int paise) {
  final val = paise / 100.0;
  return (paise % 100 == 0) ? val.toStringAsFixed(0) : val.toStringAsFixed(2);
}

/// Format countdown duration (`01:24:09` or `09:42`).
String formatCountdown(Duration d) {
  final safe = d.isNegative ? Duration.zero : d;
  final hours = safe.inHours;
  final mins = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
  final secs = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '${hours.toString().padLeft(2, '0')}:$mins:$secs';
  }
  return '$mins:$secs';
}

/// Format UTR with gentle 4-4-4 readability grouping.
String formatUtr(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && i % 4 == 0) buf.write(' ');
    buf.write(digits[i]);
  }
  return buf.toString();
}

/// Sanitize a cell before writing CSV to prevent Excel formula injection.
String sanitizeCsvCell(String? value) {
  final v = (value ?? '').replaceAll('\r', ' ').replaceAll('\n', ' ');
  if (v.isEmpty) return '';
  final first = v[0];
  if (first == '=' || first == '+' || first == '-' || first == '@' || first == '\t') {
    return "'$v";
  }
  return v;
}

/// Current IST DateTime (`UTC + 05:30`).
DateTime nowIst() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

String formatIstTime(DateTime utc) {
  final ist = utc.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateFormat('h:mm a').format(ist);
}

/// Realistic estimate of quick-commerce fees saved vs solo Zepto/Blinkit order
/// (small-cart fee + delivery fee + handling fee).
int estimateFeesSavedPaise(int orderSubtotalPaise) {
  if (orderSubtotalPaise <= 0) return 0;
  if (orderSubtotalPaise < 9900) return 5500; // ₹30 small-cart + ₹20 delivery + ₹5 handling
  if (orderSubtotalPaise < 19900) return 4000; // ₹15 small-cart + ₹20 delivery + ₹5 handling
  return 2500; // ₹20 delivery + ₹5 handling
}
