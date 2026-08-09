import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/app.dart';
import 'package:url_shortener/controllers/app_controller.dart';
import 'package:url_shortener/screens/home_screen.dart';
import 'package:url_shortener/screens/link_status_page.dart';
import 'package:url_shortener/services/api_service.dart';

import 'helpers/fake_repository.dart';

ApiService _unusedApi() => SupabaseApiService.withInvoker(
  (function, {required method, body, queryParameters}) =>
      throw StateError('The status page must not call an API.'),
);

void main() {
  testWidgets('cold start routes a status reason to LinkStatusPage', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.defaultRouteNameTestValue = '/link-status?reason=expired';
    addTearDown(dispatcher.clearDefaultRouteNameTestValue);
    final controller = AppController(FakeLinkRepository());

    await tester.pumpWidget(
      UrlShortenerApp(controller: controller, api: _unusedApi()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LinkStatusPage), findsOneWidget);
    expect(find.text('This link has expired'), findsOneWidget);
  });

  for (final testCase in [
    (
      reason: 'expired',
      title: 'This link has expired',
      description: 'This Shortly link is no longer available.',
    ),
    (
      reason: 'limit-reached',
      title: 'Click limit reached',
      description: 'This link has reached its maximum number of visits.',
    ),
    (
      reason: 'disabled',
      title: 'This link is unavailable',
      description: 'This Shortly link is no longer active.',
    ),
    (
      reason: 'not-found',
      title: 'Link not found',
      description:
          "The Shortly link you opened doesn't exist or is no longer available.",
    ),
  ]) {
    testWidgets('renders the ${testCase.reason} status reason', (tester) async {
      final controller = AppController(FakeLinkRepository());
      await tester.pumpWidget(
        UrlShortenerApp(controller: controller, api: _unusedApi()),
      );

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pushNamed('/link-status?reason=${testCase.reason}');
      await tester.pumpAndSettle();

      expect(find.byType(LinkStatusPage), findsOneWidget);
      expect(find.text(testCase.title), findsOneWidget);
      expect(find.text(testCase.description), findsOneWidget);
      expect(find.text('Go to Shortly'), findsOneWidget);
      expect(find.textContaining('{"success"'), findsNothing);
      expect(find.textContaining('supabase'), findsNothing);
    });
  }

  testWidgets('unknown reason uses the not-found message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: LinkStatusPage.fromQueryReason('unexpected')),
    );

    expect(find.text('Link not found'), findsOneWidget);
  });

  testWidgets('Go to Shortly clears the status page and returns home', (
    tester,
  ) async {
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(
      UrlShortenerApp(controller: controller, api: _unusedApi()),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('/link-status?reason=expired');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('link-status-home-button')));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(LinkStatusPage), findsNothing);
  });
}
