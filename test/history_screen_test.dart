import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/controllers/app_controller.dart';
import 'package:url_shortener/models/advanced_settings.dart';
import 'package:url_shortener/models/short_link.dart';
import 'package:url_shortener/screens/history_screen.dart';
import 'package:url_shortener/theme/app_theme.dart';
import 'package:url_shortener/utils/app_route_observer.dart';
import 'package:url_shortener/widgets/history_link_card.dart';

import 'helpers/fake_repository.dart';

void main() {
  testWidgets('history displays a clear empty state', (tester) async {
    final controller = AppController(FakeLinkRepository());
    await controller.loadHistory();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(controller: controller),
      ),
    );

    expect(find.byKey(const Key('history-empty-state')), findsOneWidget);
    expect(find.text('No shortened links yet'), findsOneWidget);
  });

  for (final width in [320.0, 375.0, 390.0, 430.0, 768.0, 1024.0, 1440.0]) {
    testWidgets('populated history has no overflow at ${width.toInt()}px', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 1000);

      final controller = AppController(
        FakeLinkRepository(initial: [FakeLinkRepository.sample()]),
      );
      await controller.loadHistory();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HistoryScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(HistoryLinkCard), findsOneWidget);
      expect(find.textContaining('Made by Layan'), findsOneWidget);
    });
  }

  testWidgets('created limited link immediately shows count and expiration', (
    tester,
  ) async {
    final expiresAt = DateTime(2026, 8, 10, 20);
    final created = FakeLinkRepository.sample(
      clickCount: 0,
      maxClicks: 5,
      expiresAt: expiresAt,
    );
    final controller = AppController(FakeLinkRepository(createResult: created));

    expect(
      await controller.createLink(
        originalUrl: created.originalUrl,
        settings: AdvancedSettings(
          expirationEnabled: true,
          customExpiration: expiresAt,
          expirationPreset: ExpirationPreset.custom,
          clickLimitEnabled: true,
          maxClicks: 5,
        ),
      ),
      isTrue,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Clicks: 0 / 5'), findsOneWidget);
    expect(find.text('Expires: Aug 10, 2026 at 8:00 PM'), findsOneWidget);
  });

  testWidgets('manual History refresh displays latest server click count', (
    tester,
  ) async {
    final cached = FakeLinkRepository.sample(maxClicks: 5);
    final repository = FakeLinkRepository(
      initial: [cached],
      serverLinks: {cached.id: cached},
    );
    final controller = AppController(repository);
    await controller.loadHistory();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Clicks: 0 / 5'), findsOneWidget);

    repository.serverLinks[cached.id] = FakeLinkRepository.sample(
      clickCount: 2,
      maxClicks: 5,
    );
    await tester.tap(find.byKey(const Key('history-refresh-button')));
    await tester.pumpAndSettle();

    expect(find.text('Clicks: 2 / 5'), findsOneWidget);
    expect(repository.refreshHistoryCalls, 2);
  });

  testWidgets('limit reached server state shows current count and status', (
    tester,
  ) async {
    final cached = FakeLinkRepository.sample(maxClicks: 5);
    final server = FakeLinkRepository.sample(
      clickCount: 5,
      maxClicks: 5,
      status: LinkStatus.limitReached,
    );
    final controller = AppController(
      FakeLinkRepository(initial: [cached], serverLinks: {cached.id: server}),
    );
    await controller.loadHistory();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Clicks: 5 / 5'), findsOneWidget);
    expect(find.text('Click limit reached'), findsOneWidget);
  });

  testWidgets('expired server state is displayed', (tester) async {
    final cached = FakeLinkRepository.sample();
    final server = FakeLinkRepository.sample(status: LinkStatus.expired);
    final controller = AppController(
      FakeLinkRepository(initial: [cached], serverLinks: {cached.id: server}),
    );
    await controller.loadHistory();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Expired'), findsOneWidget);
  });

  testWidgets('unlimited link displays count without a maximum', (
    tester,
  ) async {
    final link = FakeLinkRepository.sample(clickCount: 3);
    final controller = AppController(FakeLinkRepository(initial: [link]));
    await controller.loadHistory();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Clicks: 3'), findsOneWidget);
    expect(find.textContaining('Clicks: 3 /'), findsNothing);
  });

  testWidgets('refresh failure keeps cached History visible', (tester) async {
    final cached = FakeLinkRepository.sample(clickCount: 3, maxClicks: 10);
    final controller = AppController(
      FakeLinkRepository(initial: [cached], failHistoryRefresh: true),
    );
    await controller.loadHistory();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(HistoryLinkCard), findsOneWidget);
    expect(find.text('Clicks: 3 / 10'), findsOneWidget);
    expect(
      controller.historyRefreshMessage,
      'Could not refresh History. Showing saved information.',
    );
  });

  testWidgets('returning to History refreshes server metadata again', (
    tester,
  ) async {
    final cached = FakeLinkRepository.sample();
    final repository = FakeLinkRepository(
      initial: [cached],
      serverLinks: {cached.id: cached},
    );
    final controller = AppController(repository);
    await controller.loadHistory();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [appRouteObserver],
        home: HistoryScreen(controller: controller),
        routes: {'/cover': (_) => const Scaffold(body: Text('Cover route'))},
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.refreshHistoryCalls, 1);

    final historyContext = tester.element(find.byType(HistoryScreen));
    Navigator.of(historyContext).pushNamed('/cover');
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('Cover route'))).pop();
    await tester.pumpAndSettle();

    expect(repository.refreshHistoryCalls, 2);
  });
}
