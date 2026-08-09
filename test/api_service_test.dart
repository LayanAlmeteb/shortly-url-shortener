import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_shortener/models/advanced_settings.dart';
import 'package:url_shortener/services/api_service.dart';
import 'package:url_shortener/utils/password_verifier.dart';

void main() {
  test('HTTP 201 nested create response parses publicLink fields', () async {
    final logs = <String>[];
    final service = SupabaseApiService.withInvoker((
      function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    }) async {
      expect(function, 'create-link');
      expect(method, HttpMethod.post);
      return const EdgeFunctionResult(
        status: 201,
        data: {
          'link': {
            'id': 'c9a49109-a979-4ea7-a507-83208503ce83',
            'short_code': 'AbCdEf123456',
            'original_url': 'https://example.com/a/long/path',
            'short_url': 'https://tryshortly.pro/AbCdEf123456',
            'expires_at': '2026-08-13T12:00:00.000Z',
            'max_clicks': 20,
            'click_count': 0,
            'is_password_protected': true,
            'status': 'active',
            'created_at': '2026-08-06T12:00:00.000Z',
            'updated_at': '2026-08-06T12:00:01.000Z',
          },
        },
      );
    }, logger: logs.add);

    final link = await service.createLink(
      originalUrl: 'https://example.com/a/long/path',
      settings: const AdvancedSettings(),
    );

    expect(link.id, 'c9a49109-a979-4ea7-a507-83208503ce83');
    expect(link.shortCode, 'AbCdEf123456');
    expect(link.shortUrl, 'https://tryshortly.pro/AbCdEf123456');
    expect(link.clickCount, 0);
    expect(link.maxClicks, 20);
    expect(
      link.expiresAt,
      DateTime.parse('2026-08-13T12:00:00.000Z').toLocal(),
    );
    expect(link.isPasswordProtected, isTrue);
    expect(link.updatedAt!.isAfter(link.createdAt!), isTrue);
    expect(logs, contains('function=create-link response_status=201'));
    expect(
      logs.any((message) => message.contains('response_data_keys=[link]')),
      isTrue,
    );
  });

  test(
    'HTTP 201 response preserves nullable optionals without defaulting runtime fields',
    () async {
      final service = SupabaseApiService.withInvoker((
        function, {
        required HttpMethod method,
        Map<String, dynamic>? body,
        Map<String, String>? queryParameters,
      }) async {
        return const EdgeFunctionResult(
          status: 201,
          data: {
            'link': {
              'id': 'nullable-id',
              'short_code': 'NuLlAbLe1234',
              'original_url': 'https://example.com/nullable',
              'short_url': 'https://tryshortly.pro/NuLlAbLe1234',
              'expires_at': null,
              'max_clicks': null,
              'click_count': 0,
              'is_password_protected': false,
              'status': 'active',
              'created_at': '2026-08-06T12:00:00.000Z',
              'updated_at': '2026-08-06T12:00:00.000Z',
            },
          },
        );
      });

      final link = await service.createLink(
        originalUrl: 'https://example.com/nullable',
        settings: const AdvancedSettings(),
      );

      expect(link.expiresAt, isNull);
      expect(link.maxClicks, isNull);
      expect(link.clickCount, 0);
      expect(link.isPasswordProtected, isFalse);
      expect(link.createdAt, isNotNull);
      expect(link.updatedAt, isNotNull);
    },
  );

  test(
    'create sends the exact password_verifier field expected by the function',
    () async {
      Map<String, dynamic>? capturedBody;
      final service = SupabaseApiService.withInvoker((
        function, {
        required HttpMethod method,
        Map<String, dynamic>? body,
        Map<String, String>? queryParameters,
      }) async {
        capturedBody = body;
        return const EdgeFunctionResult(
          status: 201,
          data: {
            'link': {
              'id': 'password-id',
              'short_code': 'Password1234',
              'original_url': 'https://example.com/protected',
              'short_url': 'https://short.example/Password1234',
              'expires_at': null,
              'max_clicks': null,
              'click_count': 0,
              'is_password_protected': true,
              'status': 'active',
              'created_at': '2026-08-06T12:00:00.000Z',
              'updated_at': '2026-08-06T12:00:00.000Z',
            },
          },
        );
      });

      final verifier = PasswordVerifier.create('correct horse battery staple');
      await service.createLink(
        originalUrl: 'https://example.com/protected',
        settings: const AdvancedSettings(),
        passwordVerifier: verifier,
        newPassword: 'correct horse battery staple',
      );

      expect(capturedBody?['password_verifier'], verifier);
      expect(capturedBody?['new_password'], 'correct horse battery staple');
      expect(capturedBody?.containsKey('password'), isFalse);
    },
  );

  test(
    'create sends a Turnstile token without exposing configuration',
    () async {
      Map<String, dynamic>? capturedBody;
      final service = SupabaseApiService.withInvoker((
        function, {
        required HttpMethod method,
        Map<String, dynamic>? body,
        Map<String, String>? queryParameters,
      }) async {
        capturedBody = body;
        return const EdgeFunctionResult(
          status: 201,
          data: {
            'link': {
              'id': 'turnstile-id',
              'short_code': 'Turnstile123',
              'original_url': 'https://example.com/verified',
              'short_url': 'https://tryshortly.pro/Turnstile123',
              'expires_at': null,
              'max_clicks': null,
              'click_count': 0,
              'is_password_protected': false,
              'status': 'active',
              'created_at': '2026-08-09T12:00:00.000Z',
              'updated_at': '2026-08-09T12:00:00.000Z',
            },
          },
        );
      });

      await service.createLink(
        originalUrl: 'https://example.com/verified',
        settings: const AdvancedSettings(),
        turnstileToken: 'browser-verification-token',
      );

      expect(capturedBody?['turnstile_token'], 'browser-verification-token');
      expect(capturedBody?.containsKey('turnstile_site_key'), isFalse);
      expect(capturedBody?.containsKey('turnstile_secret_key'), isFalse);
    },
  );

  test('unlock sends code and verifier and validates destination', () async {
    Map<String, dynamic>? capturedBody;
    final service = SupabaseApiService.withInvoker((
      function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    }) async {
      expect(function, 'resolve');
      expect(method, HttpMethod.post);
      capturedBody = body;
      return const EdgeFunctionResult(
        status: 200,
        data: {'success': true, 'destination': 'https://example.com/protected'},
      );
    });
    final verifier = PasswordVerifier.create('correct-password');

    final destination = await service.unlockLink(
      code: 'AbCdEf123456',
      passwordVerifier: verifier,
    );

    expect(capturedBody, {
      'code': 'AbCdEf123456',
      'password_verifier': verifier,
    });
    expect(destination, Uri.parse('https://example.com/protected'));
  });

  for (final invalidCode in [
    'AbCdEf12345',
    'AbCdEf1234567',
    'AbCdEf_23456',
    'AbCdEf-23456',
    'AbCdEf!23456',
  ]) {
    test(
      'unlock rejects noncanonical code $invalidCode before invoking',
      () async {
        var calls = 0;
        final service = SupabaseApiService.withInvoker((
          function, {
          required HttpMethod method,
          Map<String, dynamic>? body,
          Map<String, String>? queryParameters,
        }) async {
          calls++;
          throw StateError('must not be called');
        });

        await expectLater(
          service.unlockLink(
            code: invalidCode,
            passwordVerifier: PasswordVerifier.create('correct-password'),
          ),
          throwsA(
            isA<AppException>().having(
              (error) => error.message,
              'message',
              'This unlock link is invalid or incomplete.',
            ),
          ),
        );
        expect(calls, 0);
      },
    );
  }

  test('unlock exposes an incorrect-password API error', () async {
    final service = SupabaseApiService.withInvoker((
      function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    }) async {
      return const EdgeFunctionResult(
        status: 401,
        data: {'success': false, 'message': 'Incorrect password.'},
      );
    });

    await expectLater(
      service.unlockLink(
        code: 'AbCdEf123456',
        passwordVerifier: PasswordVerifier.create('wrong-password'),
      ),
      throwsA(
        isA<AppException>().having(
          (error) => error.message,
          'message',
          'Incorrect password.',
        ),
      ),
    );
  });

  test('unlock rejects an invalid destination response', () async {
    final service = SupabaseApiService.withInvoker((
      function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    }) async {
      return const EdgeFunctionResult(
        status: 200,
        data: {'success': true, 'destination': 'javascript:alert(1)'},
      );
    });

    await expectLater(
      service.unlockLink(
        code: 'AbCdEf123456',
        passwordVerifier: PasswordVerifier.create('correct-password'),
      ),
      throwsA(isA<AppException>()),
    );
  });
}
