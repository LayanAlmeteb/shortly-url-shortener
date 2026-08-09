import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_shortener/models/advanced_settings.dart';
import 'package:url_shortener/models/short_link.dart';
import 'package:url_shortener/repositories/link_repository.dart';
import 'package:url_shortener/services/api_service.dart';
import 'package:url_shortener/services/local_history_service.dart';

class _MemoryHistory extends LocalHistoryService {
  _MemoryHistory(this.links);

  List<ShortLink> links;

  @override
  Future<List<ShortLink>> load() async => List.of(links);

  @override
  Future<void> save(List<ShortLink> links) async {
    this.links = List.of(links);
  }

  @override
  Future<void> clear() async => links = [];
}

class _StatusApi implements ApiService {
  _StatusApi({required this.responses, this.fail = false});

  final Map<String, ShortLink> responses;
  final bool fail;
  final List<String> fetchedIds = [];

  @override
  Future<ShortLink> fetchStatus(String id) async {
    fetchedIds.add(id);
    if (fail) throw const AppException('Offline.');
    return responses[id]!;
  }

  @override
  Future<ShortLink> createLink({
    required String originalUrl,
    required AdvancedSettings settings,
    String? passwordVerifier,
    String? newPassword,
    String? turnstileToken,
  }) => throw UnimplementedError();

  @override
  Future<void> deleteLink(String id) => throw UnimplementedError();

  @override
  Future<ShortLink> setActive(String id, {required bool active}) =>
      throw UnimplementedError();

  @override
  Future<Uri> unlockLink({
    required String code,
    required String passwordVerifier,
  }) => throw UnimplementedError();
}

ShortLink _link({
  int clickCount = 0,
  int? maxClicks,
  DateTime? expiresAt,
  LinkStatus status = LinkStatus.active,
}) => ShortLink(
  id: 'link-id',
  shortCode: 'AbCdEf123456',
  originalUrl: 'https://example.com/destination',
  shortUrl: 'https://tryshortly.pro/AbCdEf123456',
  createdAt: DateTime(2026, 8, 6, 12),
  updatedAt: DateTime(2026, 8, 6, 12),
  expiresAt: expiresAt,
  clickCount: clickCount,
  maxClicks: maxClicks,
  isPasswordProtected: true,
  status: status,
);

void main() {
  test('bulk refresh uses server runtime state and persists it', () async {
    final expiration = DateTime(2026, 8, 10, 20);
    final cached = _link(maxClicks: 5, expiresAt: expiration);
    final server = _link(clickCount: 2, maxClicks: 5, expiresAt: expiration);
    final local = _MemoryHistory([cached]);
    final api = _StatusApi(responses: {cached.id: server});
    final repository = LinksRepository(api: api, history: local);
    await repository.loadHistory();

    final result = await repository.refreshHistory();

    expect(api.fetchedIds, [cached.id]);
    expect(result.succeeded, isTrue);
    expect(result.links.single.clickCount, 2);
    expect(result.links.single.maxClicks, 5);
    expect(result.links.single.expiresAt, expiration);
    expect(local.links.single.clickCount, 2);
  });

  test(
    'incomplete optional server metadata does not erase good cache',
    () async {
      final expiration = DateTime(2026, 8, 10, 20);
      final cached = _link(maxClicks: 5, expiresAt: expiration);
      final server = _link(clickCount: 5, status: LinkStatus.limitReached);
      final repository = LinksRepository(
        api: _StatusApi(responses: {cached.id: server}),
        history: _MemoryHistory([cached]),
      );
      await repository.loadHistory();

      final refreshed = (await repository.refreshHistory()).links.single;

      expect(refreshed.clickCount, 5);
      expect(refreshed.status, LinkStatus.limitReached);
      expect(refreshed.maxClicks, 5);
      expect(refreshed.expiresAt, expiration);
    },
  );

  test('refresh failure returns the unchanged cached entry', () async {
    final cached = _link(clickCount: 3, maxClicks: 10);
    final local = _MemoryHistory([cached]);
    final repository = LinksRepository(
      api: _StatusApi(responses: {}, fail: true),
      history: local,
    );
    await repository.loadHistory();

    final result = await repository.refreshHistory();

    expect(result.succeeded, isFalse);
    expect(result.refreshedCount, 0);
    expect(result.failedCount, 1);
    expect(result.links.single.clickCount, 3);
    expect(local.links.single.clickCount, 3);
  });

  test('local serialization preserves expiration and maximum clicks', () async {
    SharedPreferences.setMockInitialValues({});
    final expiration = DateTime(2026, 8, 10, 20);
    final service = LocalHistoryService();
    await service.save([_link(maxClicks: 5, expiresAt: expiration)]);

    final restored = (await service.load()).single;

    expect(restored.maxClicks, 5);
    expect(restored.expiresAt, expiration);
    expect(restored.clickCount, 0);
  });
}
