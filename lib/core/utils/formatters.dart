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
      RegExp(r'(?<![₹\w])429(?!\w)').hasMatch(lower)) {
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

  if (RegExp(r'(?<![₹\w])50[234](?!\w)').hasMatch(lower) ||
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
      RegExp(r'(?<![₹\w])401(?!\w)').hasMatch(lower)) {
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
      stripped.contains('_') ||
      stripped.contains('@') ||
      stripped.contains('Exception') ||
      stripped.contains('Error') ||
      stripped.contains('status:') ||
      stripped.length > 110;

  if (stripped.isNotEmpty && !looksTechnical) {
    return stripped;
  }

  return fallback;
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

/// Returns a short IST day label (`Today`, `Tmrw`, or `28 Dec`).
String formatIstDayShort(DateTime utc) {
  final ist = utc.toUtc().add(const Duration(hours: 5, minutes: 30));
  final today = nowIst();
  final d0 = DateTime(today.year, today.month, today.day);
  final d1 = DateTime(ist.year, ist.month, ist.day);
  final diff = d1.difference(d0).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tmrw';
  return DateFormat('d MMM').format(ist);
}

/// Build an IST `DateTime` converted to UTC (`year, month, day, hour, minute` in IST).
DateTime istToUtc(int year, int month, int day, int hour, int minute) {
  return DateTime.utc(year, month, day, hour, minute)
      .subtract(const Duration(hours: 5, minutes: 30));
}

/// Canonical slot code from an IST hour/minute (e.g. `19:00 -> 7PM`, `23:30 -> 1130PM`).
String slotCodeFromIst(int hour, int minute) {
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final h12 = hour % 12 == 0 ? 12 : hour % 12;
  if (minute == 0) return '$h12$suffix';
  return '$h12${minute.toString().padLeft(2, '0')}$suffix';
}

/// Canonical slot label from an IST hour/minute (e.g. `19:00 -> 7:00 PM Drop`).
String slotLabelFromIst(int hour, int minute) {
  final dt = DateTime(2026, 1, 1, hour, minute);
  return '${DateFormat('h:mm a').format(dt)} Drop';
}

/// Realistic estimate of quick-commerce fees saved vs solo Zepto/Blinkit order
/// (small-cart fee + delivery fee + handling fee).
int estimateFeesSavedPaise(int orderSubtotalPaise) {
  if (orderSubtotalPaise <= 0) return 0;
  if (orderSubtotalPaise < 9900) return 5500; // ₹30 small-cart + ₹20 delivery + ₹5 handling
  if (orderSubtotalPaise < 19900) return 4000; // ₹15 small-cart + ₹20 delivery + ₹5 handling
  return 2500; // ₹20 delivery + ₹5 handling
}
