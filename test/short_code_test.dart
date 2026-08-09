import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/models/short_link.dart';
import 'package:url_shortener/utils/short_code.dart';

Map<String, dynamic> linkJson(String shortCode) => {
  'id': '00000000-0000-0000-0000-000000000201',
  'short_code': shortCode,
  'original_url': 'https://example.com/normal',
  'short_url': 'https://tryshortly.pro/$shortCode',
  'expires_at': null,
  'max_clicks': null,
  'click_count': 0,
  'is_password_protected': false,
  'status': 'active',
  'created_at': '2026-08-09T00:00:00.000Z',
  'updated_at': '2026-08-09T00:00:00.000Z',
};

void main() {
  group('canonical short-code validation', () {
    for (final testCase in {
      'AbCdEf123456': true,
      'AbCdEf12345': false,
      'AbCdEf1234567': false,
      'AbCdEf_23456': false,
      'AbCdEf-23456': false,
      'AbCdEf!23456': false,
    }.entries) {
      test(
        '${testCase.key} is ${testCase.value ? 'accepted' : 'rejected'}',
        () {
          expect(ShortCode.isCanonical(testCase.key), testCase.value);
        },
      );
    }
  });

  test('server and history model parsing accepts a canonical code', () {
    expect(
      ShortLink.fromJson(linkJson('AbCdEf123456')).shortCode,
      'AbCdEf123456',
    );
    expect(
      ShortLink.fromCacheJson(linkJson('AbCdEf123456')).shortCode,
      'AbCdEf123456',
    );
  });

  for (final invalidCode in [
    'AbCdEf12345',
    'AbCdEf1234567',
    'AbCdEf_23456',
    'AbCdEf-23456',
    'AbCdEf!23456',
  ]) {
    test('model parsing rejects noncanonical code $invalidCode', () {
      expect(
        () => ShortLink.fromJson(linkJson(invalidCode)),
        throwsFormatException,
      );
      expect(
        () => ShortLink.fromCacheJson(linkJson(invalidCode)),
        throwsFormatException,
      );
    });
  }
}
