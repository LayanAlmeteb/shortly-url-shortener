import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/models/advanced_settings.dart';
import 'package:url_shortener/models/short_link.dart';
import 'package:url_shortener/repositories/link_repository.dart';
import 'package:url_shortener/services/api_service.dart';
import 'package:url_shortener/services/local_history_service.dart';
import 'package:url_shortener/utils/password_verifier.dart';

class _RecordingApi implements ApiService {
  Map<String, dynamic>? lastRequest;

  @override
  Future<ShortLink> createLink({
    required String originalUrl,
    required AdvancedSettings settings,
    String? passwordVerifier,
    String? newPassword,
    String? turnstileToken,
  }) async {
    lastRequest = {
      'original_url': originalUrl,
      ...settings.toApiJson(),
      'password_verifier': passwordVerifier,
      'new_password': newPassword,
      'turnstile_token': turnstileToken,
    };
    return const ShortLink(
      id: 'password-link',
      shortCode: 'Password123',
      originalUrl: 'https://example.com/protected',
      shortUrl: 'https://short.example/Password123',
      isPasswordProtected: true,
    );
  }

  @override
  Future<void> deleteLink(String id) async {}

  @override
  Future<ShortLink> fetchStatus(String id) => throw UnimplementedError();

  @override
  Future<ShortLink> setActive(String id, {required bool active}) =>
      throw UnimplementedError();

  @override
  Future<Uri> unlockLink({
    required String code,
    required String passwordVerifier,
  }) => throw UnimplementedError();
}

class _NoopHistory extends LocalHistoryService {
  @override
  Future<void> clear() async {}

  @override
  Future<List<ShortLink>> load() async => [];

  @override
  Future<void> save(List<ShortLink> links) async {}
}

void main() {
  test(
    'password creation sends a verifier, never the plaintext password',
    () async {
      final api = _RecordingApi();
      final repository = LinksRepository(api: api, history: _NoopHistory());
      final settings = AdvancedSettings(
        passwordEnabled: true,
        expirationEnabled: true,
        expirationPreset: ExpirationPreset.oneDay,
        clickLimitEnabled: true,
        maxClicks: 3,
      );

      await repository.create(
        originalUrl: 'https://example.com/protected',
        settings: settings,
        password: 'correct horse battery staple',
      );

      final verifier = api.lastRequest?['password_verifier'] as String;
      expect(verifier, hasLength(64));
      expect(verifier, isNot('correct horse battery staple'));
      expect(api.lastRequest?['new_password'], 'correct horse battery staple');
      expect(api.lastRequest?['expires_at'], isNotNull);
      expect(api.lastRequest?['max_clicks'], 3);
      expect(api.lastRequest?.containsKey('password'), isFalse);
    },
  );

  test(
    'password creation rejects an empty password before the API call',
    () async {
      final api = _RecordingApi();
      final repository = LinksRepository(api: api, history: _NoopHistory());

      await expectLater(
        repository.create(
          originalUrl: 'https://example.com/protected',
          settings: const AdvancedSettings(passwordEnabled: true),
          password: '',
        ),
        throwsA(isA<AppException>()),
      );
      expect(api.lastRequest, isNull);
    },
  );

  test(
    'password creation rejects nine characters before the API call',
    () async {
      final api = _RecordingApi();
      final repository = LinksRepository(api: api, history: _NoopHistory());

      await expectLater(
        repository.create(
          originalUrl: 'https://example.com/protected',
          settings: const AdvancedSettings(passwordEnabled: true),
          password: '123456789',
        ),
        throwsA(
          isA<AppException>().having(
            (error) => error.message,
            'message',
            'Password must be at least 10 characters.',
          ),
        ),
      );
      expect(api.lastRequest, isNull);
    },
  );

  for (final password in ['1234567890', 'a much longer password']) {
    test('password creation accepts ${password.length} characters', () async {
      final api = _RecordingApi();
      final repository = LinksRepository(api: api, history: _NoopHistory());

      await repository.create(
        originalUrl: 'https://example.com/protected',
        settings: const AdvancedSettings(passwordEnabled: true),
        password: password,
      );

      expect(api.lastRequest?['new_password'], password);
      expect(
        api.lastRequest?['password_verifier'],
        PasswordVerifier.create(password),
      );
    });
  }
}
