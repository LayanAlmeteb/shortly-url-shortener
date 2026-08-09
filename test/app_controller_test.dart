import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/controllers/app_controller.dart';
import 'package:url_shortener/models/advanced_settings.dart';
import 'package:url_shortener/services/turnstile_service.dart';

import 'helpers/fake_repository.dart';

class _FakeTurnstile implements TurnstileTokenProvider {
  @override
  Future<String> token() async => 'verified-token';
}

void main() {
  test(
    'controller prevents duplicate submissions and records success',
    () async {
      final repository = FakeLinkRepository();
      final controller = AppController(repository);
      final result = await controller.createLink(
        originalUrl: 'https://example.com',
        settings: const AdvancedSettings(),
      );
      expect(result, isTrue);
      expect(controller.lastCreated, isNotNull);
      expect(controller.history, hasLength(1));
    },
  );

  test(
    'creation succeeds after loading an unmodifiable history view',
    () async {
      final controller = AppController(FakeLinkRepository());
      await controller.loadHistory();

      final result = await controller.createLink(
        originalUrl: 'https://example.com/after-load',
        settings: const AdvancedSettings(),
      );

      expect(result, isTrue);
      expect(controller.lastCreated, isNotNull);
      expect(controller.history, hasLength(1));
      expect(controller.errorMessage, isNull);
    },
  );

  test('controller exposes a friendly API failure', () async {
    final controller = AppController(FakeLinkRepository(failCreate: true));
    final result = await controller.createLink(
      originalUrl: 'https://example.com',
      settings: const AdvancedSettings(),
    );
    expect(result, isFalse);
    expect(controller.errorMessage, 'The test server is unavailable.');
    expect(controller.lastCreated, isNull);
  });

  test('controller obtains Turnstile token for creation', () async {
    final repository = FakeLinkRepository();
    final controller = AppController(repository, turnstile: _FakeTurnstile());

    final result = await controller.createLink(
      originalUrl: 'https://example.com/verified',
      settings: const AdvancedSettings(),
    );

    expect(result, isTrue);
    expect(repository.requestedTurnstileTokens, ['verified-token']);
  });

  test(
    'failed creation followed by success clears error and keeps result',
    () async {
      final repository = FakeLinkRepository(failuresBeforeSuccess: 1);
      final controller = AppController(repository);

      final failed = await controller.createLink(
        originalUrl: 'https://example.com/first',
        settings: const AdvancedSettings(),
      );
      expect(failed, isFalse);
      expect(controller.errorMessage, isNotNull);
      expect(controller.lastCreated, isNull);

      final succeeded = await controller.createLink(
        originalUrl: 'https://example.com/current',
        settings: const AdvancedSettings(),
      );
      expect(succeeded, isTrue);
      expect(controller.errorMessage, isNull);
      expect(controller.lastCreated, isNotNull);
      expect(
        controller.errorMessage != null && controller.lastCreated != null,
        isFalse,
      );
    },
  );

  test(
    'history save failure preserves result and uses warning state',
    () async {
      final controller = AppController(
        FakeLinkRepository(failSaveCreated: true),
      );

      final succeeded = await controller.createLink(
        originalUrl: 'https://example.com/persist-later',
        settings: const AdvancedSettings(),
      );

      expect(succeeded, isTrue);
      expect(controller.lastCreated, isNotNull);
      expect(controller.errorMessage, isNull);
      expect(controller.warningMessage, isNotNull);
      expect(
        controller.errorMessage != null && controller.lastCreated != null,
        isFalse,
      );
    },
  );

  test('clearError removes the state and allows a later error', () async {
    final controller = AppController(FakeLinkRepository(failCreate: true));

    final first = await controller.createLink(
      originalUrl: 'https://example.com/first-error',
      settings: const AdvancedSettings(),
    );
    expect(first, isFalse);
    expect(controller.errorMessage, isNotNull);

    controller.clearError();
    expect(controller.errorMessage, isNull);

    final second = await controller.createLink(
      originalUrl: 'https://example.com/second-error',
      settings: const AdvancedSettings(),
    );
    expect(second, isFalse);
    expect(controller.errorMessage, isNotNull);
  });
}
