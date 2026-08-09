import 'package:flutter/foundation.dart';

import '../models/advanced_settings.dart';
import '../models/short_link.dart';
import '../repositories/link_repository.dart';
import '../services/api_service.dart';
import '../services/turnstile_service.dart';

class AppController extends ChangeNotifier {
  AppController(this._repository, {this.turnstile});
  final LinkRepository _repository;
  final TurnstileTokenProvider? turnstile;

  List<ShortLink> _history = [];
  List<ShortLink> get history => List.unmodifiable(_history);
  ShortLink? lastCreated;
  bool isCreating = false;
  bool isLoadingHistory = true;
  bool isRefreshingHistory = false;
  String? errorMessage;
  String? warningMessage;
  String? historyRefreshMessage;
  Future<void>? _historyLoad;
  Future<bool>? _historyRefresh;

  Future<void> loadHistory() => _historyLoad ??= _loadHistory();

  Future<void> _loadHistory() async {
    isLoadingHistory = true;
    notifyListeners();
    try {
      _history = List<ShortLink>.of(await _repository.loadHistory());
    } catch (_) {
      historyRefreshMessage = 'Local history could not be loaded.';
    } finally {
      isLoadingHistory = false;
      notifyListeners();
    }
  }

  Future<bool> refreshHistory() =>
      _historyRefresh ??= _refreshAllHistory().whenComplete(() {
        _historyRefresh = null;
      });

  Future<bool> _refreshAllHistory() async {
    await loadHistory();
    if (_history.isEmpty) {
      historyRefreshMessage = null;
      return true;
    }

    isRefreshingHistory = true;
    historyRefreshMessage = null;
    notifyListeners();
    try {
      final result = await _repository.refreshHistory();
      _history = List<ShortLink>.of(result.links);
      if (result.failedCount > 0) {
        historyRefreshMessage = result.refreshedCount == 0
            ? 'Could not refresh History. Showing saved information.'
            : 'Some links could not be refreshed. Showing their saved information.';
      } else if (result.persistenceFailed) {
        historyRefreshMessage =
            'History was refreshed, but the updates could not be saved locally.';
      }
      return result.succeeded;
    } catch (_) {
      historyRefreshMessage =
          'Could not refresh History. Showing saved information.';
      return false;
    } finally {
      isRefreshingHistory = false;
      notifyListeners();
    }
  }

  Future<bool> createLink({
    required String originalUrl,
    required AdvancedSettings settings,
    String? password,
  }) async {
    if (isCreating) return false;
    errorMessage = null;
    warningMessage = null;
    lastCreated = null;
    isCreating = true;
    notifyListeners();
    try {
      final turnstileToken = await turnstile?.token();
      final link = await _repository.create(
        originalUrl: originalUrl,
        settings: settings,
        password: password,
        turnstileToken: turnstileToken,
      );
      errorMessage = null;
      lastCreated = link;
      _replace(link);
      try {
        await _repository.saveCreatedLink(link);
      } catch (_) {
        warningMessage =
            'Link created, but it could not be saved to local history.';
        notifyListeners();
      }
      return true;
    } on AppException catch (error) {
      lastCreated = null;
      warningMessage = null;
      errorMessage = error.message;
      return false;
    } catch (_) {
      lastCreated = null;
      warningMessage = null;
      errorMessage = 'Something went wrong. Please try again.';
      return false;
    } finally {
      isCreating = false;
      notifyListeners();
    }
  }

  void clearResult() {
    lastCreated = null;
    errorMessage = null;
    warningMessage = null;
    notifyListeners();
  }

  /// Clears only the displayed error, preserving the form values and result.
  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

  Future<bool> refresh(String id) => _manage(() => _repository.refresh(id));
  Future<bool> setActive(String id, {required bool active}) =>
      _manage(() => _repository.setActive(id, active: active));

  Future<bool> delete(String id) async {
    try {
      await _repository.delete(id);
      _history.removeWhere((link) => link.id == id);
      notifyListeners();
      return true;
    } on AppException catch (error) {
      errorMessage = error.message;
      notifyListeners();
      return false;
    }
  }

  Future<void> clearHistory() async {
    await _repository.clearHistory();
    _history = [];
    notifyListeners();
  }

  Future<bool> _manage(Future<ShortLink> Function() action) async {
    try {
      final link = await action();
      _replace(link);
      return true;
    } on AppException catch (error) {
      errorMessage = error.message;
      notifyListeners();
      return false;
    }
  }

  void _replace(ShortLink link) {
    _history.removeWhere((item) => item.id == link.id);
    _history.insert(0, link);
    if (lastCreated?.id == link.id) lastCreated = link;
    notifyListeners();
  }
}
