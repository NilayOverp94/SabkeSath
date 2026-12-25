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

/// Format a cooldown duration in seconds as `MM:SS` (e.g. `120` → `02:00`).
String formatCooldown(int seconds) {
  final clamped = seconds < 0 ? 0 : seconds;
  final m = (clamped ~/ 60).toString().padLeft(2, '0');
  final s = (clamped % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Converts raw backend/network/Supabase exceptions into calm, user-friendly
/// messages without ever exposing status codes, HTML, URLs, or stack traces.
String friendlyErrorMessage(
  Object error, {
  String fallback = 'Something went wrong. Please try again in a moment.',
}) {
  final raw = error.toString();
  final lower = raw.toLowerCase();

  // Check for clean server-supplied JSON error text when safe
  if (lower.contains('wait 2 minute') ||
      lower.contains('wait 120') ||
      lower.contains('wait 60') ||
      lower.contains('too many requests') ||
      lower.contains('429')) {
    if (lower.contains('hour')) {
      return 'Too many OTP requests for this number. Please try again in an hour.';
    }
    if (lower.contains('attempt')) {
      return 'Too many incorrect attempts. Please request a new OTP.';
    }
    return 'Please wait 2 minutes before requesting another OTP.';
  }

  if (lower.contains('incorrect otp') || lower.contains('invalid otp')) {
    final m = RegExp(r'incorrect otp\.[^"\n},]*', caseSensitive: false)
        .firstMatch(raw);
    if (m != null) return m.group(0)!.trim();
    return 'Incorrect OTP. Please check the code and try again.';
  }

  if (lower.contains('otp expired')) {
    return 'That OTP has expired. Please request a new code.';
  }

  if (lower.contains('no active otp')) {
    return 'No active OTP found. Please request a new code.';
  }

  if (lower.contains('valid 10-digit')) {
    return 'Please enter a valid 10-digit mobile number.';
  }

  if (lower.contains('502') ||
      lower.contains('503') ||
      lower.contains('504') ||
      lower.contains('bad gateway') ||
      lower.contains('gateway unreachable') ||
      lower.contains('trycloudflare') ||
      lower.contains('dns error') ||
      lower.contains('failed to lookup') ||
      lower.contains('<!doctype') ||
      lower.contains('<html')) {
    return 'OTP service is temporarily unavailable. Please try again in a few minutes.';
  }

  if (lower.contains('socketexception') ||
      lower.contains('clientexception') ||
      lower.contains('network') ||
      lower.contains('failed host lookup') ||
      lower.contains('connection refused') ||
      lower.contains('timed out') ||
      lower.contains('timeout')) {
    return 'Please check your internet connection and try again.';
  }

  if (lower.contains('invalid login credentials') ||
      lower.contains('wrong email')) {
    return 'Incorrect details. Please check and try again.';
  }

  if (lower.contains('jwt') ||
      lower.contains('session expired') ||
      lower.contains('unauthorized') ||
      lower.contains('401')) {
    return 'Your session has expired. Please sign in again.';
  }

  // Strip Dart error wrapper only if the message looks completely safe & plain
  final stripped = raw
      .replaceFirst(RegExp(r'^Bad state:\s*'), '')
      .replaceFirst(RegExp(r'^Exception:\s*'), '')
      .replaceFirst(RegExp(r'^StateError:\s*'), '')
      .trim();

  final looksTechnical = stripped.contains('(') ||
      stripped.contains('{') ||
      stripped.contains('<') ||
      stripped.contains('http') ||
      stripped.contains('Exception') ||
      stripped.contains('Error') ||
      stripped.contains('status:') ||
      stripped.length > 110;

  if (stripped.isNotEmpty && !looksTechnical) {
    return stripped;
  }

  return fallback;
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
