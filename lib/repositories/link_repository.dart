import '../models/advanced_settings.dart';
import '../models/short_link.dart';
import '../services/api_service.dart';
import '../services/local_history_service.dart';
import '../utils/password_verifier.dart';
import '../utils/validators.dart';

abstract interface class LinkRepository {
  Future<List<ShortLink>> loadHistory();
  Future<HistoryRefreshResult> refreshHistory();
  Future<ShortLink> create({
    required String originalUrl,
    required AdvancedSettings settings,
    String? password,
    String? turnstileToken,
  });
  Future<void> saveCreatedLink(ShortLink link);
  Future<ShortLink> refresh(String id);
  Future<ShortLink> setActive(String id, {required bool active});
  Future<void> delete(String id);
  Future<void> clearHistory();
}

class HistoryRefreshResult {
  const HistoryRefreshResult({
    required this.links,
    required this.refreshedCount,
    required this.failedCount,
    this.persistenceFailed = false,
  });

  final List<ShortLink> links;
  final int refreshedCount;
  final int failedCount;
  final bool persistenceFailed;

  bool get succeeded => failedCount == 0 && !persistenceFailed;
}

class LinksRepository implements LinkRepository {
  LinksRepository({required this.api, required this.history});

  final ApiService api;
  final LocalHistoryService history;
  List<ShortLink> _links = [];

  @override
  Future<List<ShortLink>> loadHistory() async {
    _links = await history.load();
    return List.unmodifiable(_links);
  }

  @override
  Future<HistoryRefreshResult> refreshHistory() async {
    final cachedLinks = List<ShortLink>.of(_links);
    if (cachedLinks.isEmpty) {
      return const HistoryRefreshResult(
        links: [],
        refreshedCount: 0,
        failedCount: 0,
      );
    }

    final outcomes = await Future.wait(
      cachedLinks.map((cached) async {
        try {
          final server = await api.fetchStatus(cached.id);
          if (server.id != cached.id) {
            throw const FormatException('Link ID mismatch.');
          }
          return _RefreshOutcome(
            server.withCachedMetadataFallback(cached),
            succeeded: true,
          );
        } catch (_) {
          return _RefreshOutcome(cached, succeeded: false);
        }
      }),
    );

    _links = outcomes.map((outcome) => outcome.link).toList();
    final refreshedCount = outcomes
        .where((outcome) => outcome.succeeded)
        .length;
    var persistenceFailed = false;
    if (refreshedCount > 0) {
      try {
        await history.save(_links);
      } catch (_) {
        persistenceFailed = true;
      }
    }
    return HistoryRefreshResult(
      links: List.unmodifiable(_links),
      refreshedCount: refreshedCount,
      failedCount: outcomes.length - refreshedCount,
      persistenceFailed: persistenceFailed,
    );
  }

  @override
  Future<ShortLink> create({
    required String originalUrl,
    required AdvancedSettings settings,
    String? password,
    String? turnstileToken,
  }) async {
    if (settings.passwordEnabled) {
      final validationError = Validators.newPassword(password ?? '');
      if (validationError != null) throw AppException(validationError);
    }
    final verifier = settings.passwordEnabled && password != null
        ? PasswordVerifier.create(password)
        : null;
    return api.createLink(
      originalUrl: originalUrl,
      settings: settings,
      passwordVerifier: verifier,
      newPassword: settings.passwordEnabled ? password : null,
      turnstileToken: turnstileToken,
    );
  }

  @override
  Future<void> saveCreatedLink(ShortLink link) async {
    _upsert(link);
    await history.save(_links);
  }

  @override
  Future<ShortLink> refresh(String id) async {
    final server = await api.fetchStatus(id);
    final cached = _cachedLink(id);
    final link = cached == null
        ? server
        : server.withCachedMetadataFallback(cached);
    _upsert(link);
    await history.save(_links);
    return link;
  }

  @override
  Future<ShortLink> setActive(String id, {required bool active}) async {
    final server = await api.setActive(id, active: active);
    final cached = _cachedLink(id);
    final link = cached == null
        ? server
        : server.withCachedMetadataFallback(cached);
    _upsert(link);
    await history.save(_links);
    return link;
  }

  @override
  Future<void> delete(String id) async {
    await api.deleteLink(id);
    _links.removeWhere((link) => link.id == id);
    await history.save(_links);
  }

  @override
  Future<void> clearHistory() async {
    _links = [];
    await history.clear();
  }

  void _upsert(ShortLink link) {
    _links.removeWhere((item) => item.id == link.id);
    _links.insert(0, link);
  }

  ShortLink? _cachedLink(String id) {
    for (final link in _links) {
      if (link.id == id) return link;
    }
    return null;
  }
}

class _RefreshOutcome {
  const _RefreshOutcome(this.link, {required this.succeeded});

  final ShortLink link;
  final bool succeeded;
}
