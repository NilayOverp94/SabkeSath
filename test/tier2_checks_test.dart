import 'package:flutter_test/flutter_test.dart';
import 'package:sabkesath/core/utils/formatters.dart';

void main() {
  group('formatCooldown', () {
    test('formats MM:SS cleanly including boundaries', () {
      expect(formatCooldown(120), '02:00');
      expect(formatCooldown(65), '01:05');
      expect(formatCooldown(9), '00:09');
      expect(formatCooldown(0), '00:00');
      expect(formatCooldown(-5), '00:00');
    });
  });

  group('friendlyErrorMessage', () {
    test('sanitizes backend status codes, HTML, DNS, and tunnel URLs', () {
      final htmlErr =
          'Qma(status: 502, details: {error: SMS gateway unreachable (502)., detail: <!DOCTYPE html><html>Bad Gateway</html>})';
      expect(
        friendlyErrorMessage(htmlErr),
        'OTP service is temporarily unavailable. Please try again in a few minutes.',
      );

      final dnsErr =
          'Rma(status: 500, details: {error: dns error: failed to lookup address https://abc.trycloudflare.com/api/send})';
      expect(
        friendlyErrorMessage(dnsErr),
        'OTP service is temporarily unavailable. Please try again in a few minutes.',
      );
    });

    test('maps rate limits and expired/wrong OTP calmly', () {
      expect(
        friendlyErrorMessage('Please wait 2 minutes before requesting another OTP.'),
        'Please wait 2 minutes before requesting another OTP.',
      );
      expect(
        friendlyErrorMessage('Incorrect OTP. 4 attempts left.'),
        'Incorrect OTP. 4 attempts left.',
      );
      expect(
        friendlyErrorMessage('OTP expired. Please request a new code.'),
        'That OTP has expired. Please request a new code.',
      );
    });

    test('does not false-positive on normal amounts containing 429 or 502', () {
      expect(
        friendlyErrorMessage('Cart total ₹429 exceeds limit.'),
        'Cart total ₹429 exceeds limit.',
      );
      expect(
        friendlyErrorMessage('Save ₹502 on your next pool.'),
        'Save ₹502 on your next pool.',
      );
    });

    test('blocks SQL column names and email-bearing technical errors', () {
      expect(
        friendlyErrorMessage('column room_number does not exist'),
        'Something went wrong. Please try again in a moment.',
      );
      expect(
        friendlyErrorMessage('duplicate key for admin@example.com'),
        'Something went wrong. Please try again in a moment.',
      );
    });
  });

  group('UI formatting helpers', () {
    test('formatTitleCase normalizes hostel block names', () {
      expect(formatTitleCase('cordoba'), 'Cordoba');
      expect(formatTitleCase('  NEW   HOSTEL '), 'New Hostel');
    });

    test('formatVariantLabel cleans bare numeric weights', () {
      expect(formatVariantLabel('125.25'), '125g');
      expect(formatVariantLabel('300ml'), '300ml');
      expect(formatVariantLabel('172 Pages'), '172 Pages');
    });

    test('formatSmartCutoff shows weekday when >24h away and timer when <24h', () {
      final now = DateTime.utc(2026, 12, 26, 12, 0);
      final farCutoff = now.add(const Duration(hours: 54));
      expect(formatSmartCutoff(farCutoff, now), startsWith('Locks '));
      expect(formatSmartCutoff(farCutoff, now), isNot(contains('54:')));
      final nearCutoff = now.add(const Duration(minutes: 9, seconds: 42));
      expect(formatSmartCutoff(nearCutoff, now), 'Locks in 09:42');
    });
  });
}
