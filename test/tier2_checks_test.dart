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

  group('IST slot helpers', () {
    test('istToUtc converts exact IST date and time accurately', () {
      final utc = istToUtc(2026, 12, 27, 19, 0);
      expect(utc.toIso8601String(), '2026-12-27T13:30:00.000Z');
      expect(formatIstTime(utc), '7:00 PM');

      final lateUtc = istToUtc(2026, 12, 27, 23, 30);
      expect(lateUtc.toIso8601String(), '2026-12-27T18:00:00.000Z');
      expect(formatIstTime(lateUtc), '11:30 PM');

      final midnightUtc = istToUtc(2026, 12, 28, 0, 0);
      expect(midnightUtc.toIso8601String(), '2026-12-27T18:30:00.000Z');
      expect(formatIstTime(midnightUtc), '12:00 AM');
    });

    test('slotCodeFromIst and slotLabelFromIst format cleanly', () {
      expect(slotCodeFromIst(19, 0), '7PM');
      expect(slotLabelFromIst(19, 0), '7:00 PM Drop');
      expect(slotCodeFromIst(23, 30), '1130PM');
      expect(slotLabelFromIst(23, 30), '11:30 PM Drop');
      expect(slotCodeFromIst(0, 0), '12AM');
      expect(slotLabelFromIst(0, 0), '12:00 AM Drop');
    });
  });
}
