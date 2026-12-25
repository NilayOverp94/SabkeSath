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
}
