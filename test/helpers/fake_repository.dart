import 'package:url_shortener/models/advanced_settings.dart';
import 'package:url_shortener/models/short_link.dart';
import 'package:url_shortener/repositories/link_repository.dart';
import 'package:url_shortener/services/api_service.dart';

class FakeLinkRepository implements LinkRepository {
  FakeLinkRepository({
    this.failCreate = false,
    int failuresBeforeSuccess = 0,
    this.failSaveCreated = false,
    this.failHistoryRefresh = false,
    List<ShortLink>? initial,
    Map<String, ShortLink>? serverLinks,
    this.createResult,
  }) : remainingCreateFailures = failuresBeforeSuccess,
       links = [...?initial],
       serverLinks = {...?serverLinks};

  final bool failCreate;
  final bool failSaveCreated;
  final bool failHistoryRefresh;
  final ShortLink? createResult;
  int remainingCreateFailures;
  final List<ShortLink> links;
  final Map<String, ShortLink> serverLinks;
  final List<String> requestedUrls = [];
  final List<String?> requestedTurnstileTokens = [];
  int createCalls = 0;
  int refreshHistoryCalls = 0;

  static ShortLink sample({
    String id = 'link-1',
    int clickCount = 0,
    int? maxClicks,
    DateTime? expiresAt,
    LinkStatus status = LinkStatus.active,
  }) => ShortLink(
    id: id,
    shortCode: 'AbCdEf123456',
    originalUrl: 'https://example.com/a/long/path',
    shortUrl: 'https://short.example/AbCdEf123456',
    createdAt: DateTime(2026, 8, 6, 12),
    updatedAt: DateTime(2026, 8, 6, 12),
    expiresAt: expiresAt,
    clickCount: clickCount,
    maxClicks: maxClicks,
    isPasswordProtected: false,
    status: status,
  );

  @override
  Future<void> clearHistory() async => links.clear();

  @override
  Future<ShortLink> create({
    required String originalUrl,
    required AdvancedSettings settings,
    String? password,
    String? turnstileToken,
  }) async {
    createCalls++;
    requestedUrls.add(originalUrl);
    requestedTurnstileTokens.add(turnstileToken);
    if (failCreate || remainingCreateFailures > 0) {
      if (remainingCreateFailures > 0) remainingCreateFailures--;
      throw const AppException('The test server is unavailable.');
    }
    return createResult ?? sample();
  }

  @override
  Future<void> saveCreatedLink(ShortLink link) async {
    if (failSaveCreated) {
      throw StateError('simulated SharedPreferences write failure');
    }
    links.removeWhere((item) => item.id == link.id);
    links.insert(0, link);
  }

  @override
  Future<void> delete(String id) async =>
      links.removeWhere((link) => link.id == id);

  @override
  Future<List<ShortLink>> loadHistory() async => List.unmodifiable(links);

  @override
  Future<HistoryRefreshResult> refreshHistory() async {
    refreshHistoryCalls++;
    if (failHistoryRefresh) {
      return HistoryRefreshResult(
        links: List.unmodifiable(links),
        refreshedCount: 0,
        failedCount: links.length,
      );
    }
    var refreshedCount = 0;
    for (var index = 0; index < links.length; index++) {
      final server = serverLinks[links[index].id];
      if (server != null) {
        links[index] = server;
        refreshedCount++;
      }
    }
    return HistoryRefreshResult(
      links: List.unmodifiable(links),
      refreshedCount: refreshedCount,
      failedCount: links.length - refreshedCount,
    );
  }

  @override
  Future<ShortLink> refresh(String id) async =>
      links.firstWhere((link) => link.id == id);

  @override
  Future<ShortLink> setActive(String id, {required bool active}) async {
    final old = links.firstWhere((link) => link.id == id);
    final updated = ShortLink(
      id: old.id,
      shortCode: old.shortCode,
      originalUrl: old.originalUrl,
      shortUrl: old.shortUrl,
      createdAt: old.createdAt,
      updatedAt: old.updatedAt,
      expiresAt: old.expiresAt,
      clickCount: old.clickCount,
      maxClicks: old.maxClicks,
      isPasswordProtected: old.isPasswordProtected,
      status: active ? LinkStatus.active : LinkStatus.disabled,
    );
    links
      ..remove(old)
      ..insert(0, updated);
    return updated;
  }
}
