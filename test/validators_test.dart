import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/utils/validators.dart';

void main() {
  group('URL validation', () {
    test('rejects an empty URL', () {
      expect(Validators.url('  '), isNotNull);
    });

    test('rejects invalid and unsafe URLs', () {
      expect(Validators.url('example.com'), isNotNull);
      expect(Validators.url('ftp://example.com/file'), isNotNull);
      expect(Validators.url('http://localhost/admin'), isNotNull);
      expect(Validators.url('http://192.168.1.4/private'), isNotNull);
      expect(Validators.url('https://user:pass@example.com'), isNotNull);
    });

    test('accepts valid HTTP and HTTPS URLs', () {
      expect(Validators.url(' https://example.com/a?q=1 '), isNull);
      expect(Validators.url('http://openai.com'), isNull);
    });
  });

  group('Password validation', () {
    test('rejects passwords shorter than six characters', () {
      expect(Validators.password('12345'), isNotNull);
    });

    test('rejects a password mismatch', () {
      expect(
        Validators.confirmPassword('abcdef', 'abcdeg'),
        'Passwords do not match.',
      );
    });

    test('accepts matching valid passwords', () {
      expect(Validators.password('abcdef'), isNull);
      expect(Validators.confirmPassword('abcdef', 'abcdef'), isNull);
    });

    test('new passwords require at least ten characters', () {
      expect(
        Validators.newPassword('123456789'),
        'Password must be at least 10 characters.',
      );
      expect(Validators.newPassword('1234567890'), isNull);
      expect(Validators.newPassword('a much longer password'), isNull);
    });

    test('new password confirmation preserves the mismatch message', () {
      expect(
        Validators.confirmNewPassword('1234567890', '1234567891'),
        'Passwords do not match.',
      );
    });
  });

  group('Expiration validation', () {
    final now = DateTime(2026, 8, 6, 12);

    test('rejects missing and past dates', () {
      expect(Validators.expiration(null, now: now), isNotNull);
      expect(
        Validators.expiration(
          now.subtract(const Duration(seconds: 1)),
          now: now,
        ),
        isNotNull,
      );
    });

    test('accepts a future date', () {
      expect(
        Validators.expiration(now.add(const Duration(hours: 1)), now: now),
        isNull,
      );
    });
  });

  group('Click limit validation', () {
    test('rejects invalid click limits', () {
      for (final value in ['', '0', '-1', '1.5', 'abc']) {
        expect(Validators.clickLimit(value), isNotNull, reason: value);
      }
    });

    test('accepts positive whole numbers', () {
      expect(Validators.clickLimit('1'), isNull);
      expect(Validators.clickLimit('200'), isNull);
    });
  });
}
