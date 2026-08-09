import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/controllers/app_controller.dart';
import 'package:url_shortener/models/advanced_settings.dart';
import 'package:url_shortener/models/short_link.dart';
import 'package:url_shortener/repositories/link_repository.dart';
import 'package:url_shortener/services/api_service.dart';
import 'package:url_shortener/services/local_history_service.dart';

class _SuccessfulApi implements ApiService {
  @override
  Future<ShortLink> createLink({
    required String originalUrl,
    required AdvancedSettings settings,
    String? passwordVerifier,
    String? newPassword,
    String? turnstileToken,
  }) async => ShortLink(
    id: 'created-id',
    shortCode: 'AbCdEf123456',
    originalUrl: originalUrl,
    shortUrl: 'https://short.example/AbCdEf123456',
    createdAt: DateTime.utc(2026, 8, 6),
    clickCount: 0,
    isPasswordProtected: false,
    status: LinkStatus.active,
  );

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

class _FailingHistory extends LocalHistoryService {
  @override
  Future<void> save(List<ShortLink> links) async {
    throw StateError('simulated SharedPreferences write failure');
  }
}

void main() {
  test('history-save failure does not hide remote creation success', () async {
    final controller = AppController(
      LinksRepository(api: _SuccessfulApi(), history: _FailingHistory()),
    );

    final success = await controller.createLink(
      originalUrl: 'https://example.com/a/long/path',
      settings: const AdvancedSettings(),
    );

    expect(success, isTrue);
    expect(controller.lastCreated?.id, 'created-id');
    expect(controller.errorMessage, isNull);
    expect(
      controller.warningMessage,
      'Link created, but it could not be saved to local history.',
    );
  });
}
