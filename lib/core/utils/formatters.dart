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

/// Smart cutoff label:
/// - If >24 hours away: human-readable `"Locks Mon, 5:50 PM"` (no ugly `"54:01:03"`).
/// - If <=24 hours away: live `"Locks in 02:14:09"` or `"Locks in 09:42"`.
String formatSmartCutoff(DateTime cutoffAt, DateTime now) {
  final rem = cutoffAt.difference(now);
  if (rem.isNegative) return 'Locked';
  if (rem.inHours >= 24) {
    final ist = cutoffAt.toUtc().add(const Duration(hours: 5, minutes: 30));
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dow = days[ist.weekday - 1];
    return 'Locks $dow, ${formatIstTime(cutoffAt)}';
  }
  return 'Locks in ${formatCountdown(rem)}';
}

/// Normalizes user-entered hostel block names like `"cordoba"` -> `"Cordoba"`.
String formatTitleCase(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  return trimmed
      .split(RegExp(r'\s+'))
      .map((w) => w.isEmpty
          ? w
          : '${w[0].toUpperCase()}${w.length > 1 ? w.substring(1).toLowerCase() : ''}')
      .join(' ');
}

/// Sanitizes catalog pack sizes so bare numeric strings like `"125.25"` render
/// cleanly with units (`"125g"`).
String formatVariantLabel(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return t;
  final numOnly = RegExp(r'^(\d+(?:\.\d+)?)$').firstMatch(t);
  if (numOnly != null) {
    final val = double.tryParse(numOnly.group(1)!);
    if (val != null) return '${val.round()}g';
  }
  // Fix truncated-looking spacing or extra decimals like "125.0g"
  final decUnit = RegExp(r'^(\d+)\.\d+\s*(g|gm|ml|kg|l|pc|pcs)$', caseSensitive: false)
      .firstMatch(t);
  if (decUnit != null) {
    return '${decUnit.group(1)}${decUnit.group(2)!.toLowerCase()}';
  }
  return t;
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

/// Realistic estimate of quick-commerce fees saved vs solo Zepto/Blinkit order
/// (small-cart fee + delivery fee + handling fee).
int estimateFeesSavedPaise(int orderSubtotalPaise) {
  if (orderSubtotalPaise <= 0) return 0;
  if (orderSubtotalPaise < 9900) return 5500; // ₹30 small-cart + ₹20 delivery + ₹5 handling
  if (orderSubtotalPaise < 19900) return 4000; // ₹15 small-cart + ₹20 delivery + ₹5 handling
  return 2500; // ₹20 delivery + ₹5 handling
}
