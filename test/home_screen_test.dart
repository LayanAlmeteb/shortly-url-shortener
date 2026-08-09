import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/controllers/app_controller.dart';
import 'package:url_shortener/screens/home_screen.dart';
import 'package:url_shortener/theme/app_theme.dart';

import 'helpers/fake_repository.dart';

Widget testApp(AppController controller) => MaterialApp(
  theme: AppTheme.light,
  home: HomeScreen(controller: controller),
  routes: {'/history': (_) => const SizedBox()},
);

void main() {
  testWidgets('advanced settings are collapsed and fields are conditional', (
    tester,
  ) async {
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(testApp(controller));

    expect(find.byKey(const Key('password-field')), findsNothing);
    await tester.tap(find.text('Advanced Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Password Protection'), findsOneWidget);
    expect(find.byKey(const Key('password-field')), findsNothing);

    await tester.tap(find.text('Password Protection'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('password-field')), findsOneWidget);
    expect(find.byKey(const Key('confirm-password-field')), findsOneWidget);
  });

  testWidgets('submit remains disabled while form is invalid', (tester) async {
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(testApp(controller));

    FilledButton button = tester.widget(
      find.byKey(const Key('shorten-button')),
    );
    expect(button.onPressed, isNull);
    await tester.enterText(find.byKey(const Key('url-field')), 'not-a-url');
    await tester.pump();
    button = tester.widget(find.byKey(const Key('shorten-button')));
    expect(button.onPressed, isNull);
  });

  testWidgets('password minimum length updates live while typing', (
    tester,
  ) async {
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(testApp(controller));
    await tester.tap(find.text('Advanced Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Password Protection'));
    await tester.pumpAndSettle();

    expect(find.text('Password must be at least 10 characters.'), findsNothing);

    await tester.enterText(find.byKey(const Key('password-field')), '1');
    await tester.pump();
    expect(
      find.text('Password must be at least 10 characters.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('password-field')),
      '123456789',
    );
    await tester.pump();
    expect(
      find.text('Password must be at least 10 characters.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('password-field')),
      '1234567890',
    );
    await tester.pump();
    expect(find.text('Password must be at least 10 characters.'), findsNothing);
  });

  testWidgets('password length and mismatch errors update independently', (
    tester,
  ) async {
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(testApp(controller));
    await tester.enterText(
      find.byKey(const Key('url-field')),
      'https://example.com/protected',
    );
    await tester.tap(find.text('Advanced Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Password Protection'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('password-field')),
      '123456789',
    );
    await tester.enterText(
      find.byKey(const Key('confirm-password-field')),
      '123456780',
    );
    await tester.pump();

    expect(
      find.text('Password must be at least 10 characters.'),
      findsOneWidget,
    );
    expect(find.text('Passwords do not match.'), findsOneWidget);
    FilledButton button = tester.widget(
      find.byKey(const Key('shorten-button')),
    );
    expect(button.onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('password-field')),
      '1234567890',
    );
    await tester.pump();

    expect(find.text('Password must be at least 10 characters.'), findsNothing);
    expect(find.text('Passwords do not match.'), findsOneWidget);
    button = tester.widget(find.byKey(const Key('shorten-button')));
    expect(button.onPressed, isNull);
  });

  testWidgets('short password mismatch is shown immediately', (tester) async {
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(testApp(controller));
    await tester.enterText(
      find.byKey(const Key('url-field')),
      'https://example.com/protected',
    );
    await tester.tap(find.text('Advanced Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Password Protection'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('password-field')),
      '123456789',
    );
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('confirm-password-field')),
      '123456780',
    );
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsOneWidget);
    FilledButton button = tester.widget(
      find.byKey(const Key('shorten-button')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('password mismatch updates from either field and clears', (
    tester,
  ) async {
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(testApp(controller));
    await tester.enterText(
      find.byKey(const Key('url-field')),
      'https://example.com/protected',
    );
    await tester.tap(find.text('Advanced Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Password Protection'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('password-field')),
      '1234567890',
    );
    await tester.enterText(
      find.byKey(const Key('confirm-password-field')),
      '1234567891',
    );
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsOneWidget);
    FilledButton button = tester.widget(
      find.byKey(const Key('shorten-button')),
    );
    expect(button.onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('confirm-password-field')),
      '1234567890',
    );
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsNothing);
    button = tester.widget(find.byKey(const Key('shorten-button')));
    expect(button.onPressed, isNotNull);

    await tester.enterText(
      find.byKey(const Key('password-field')),
      '0987654321',
    );
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsOneWidget);
    button = tester.widget(find.byKey(const Key('shorten-button')));
    expect(button.onPressed, isNull);
  });

  testWidgets('successful link creation displays result card', (tester) async {
    final repository = FakeLinkRepository();
    final controller = AppController(repository);
    await tester.pumpWidget(testApp(controller));

    await tester.enterText(
      find.byKey(const Key('url-field')),
      'https://example.com/long',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('shorten-button')));
    await tester.pumpAndSettle();

    expect(repository.createCalls, 1);
    expect(find.byKey(const Key('result-card')), findsOneWidget);
    expect(find.text('https://short.example/AbCdEf123456'), findsOneWidget);
  });

  testWidgets('API failure keeps URL and shows retry panel', (tester) async {
    final controller = AppController(FakeLinkRepository(failCreate: true));
    await tester.pumpWidget(testApp(controller));

    const input = 'https://example.com/still-here';
    await tester.enterText(find.byKey(const Key('url-field')), input);
    await tester.pump();
    await tester.tap(find.byKey(const Key('shorten-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('api-error-panel')), findsOneWidget);
    expect(find.text('The test server is unavailable.'), findsOneWidget);
    final field = tester.widget<TextFormField>(
      find.byKey(const Key('url-field')),
    );
    expect(field.controller?.text, input);
  });

  testWidgets('error can be dismissed and a later error can appear', (
    tester,
  ) async {
    final controller = AppController(FakeLinkRepository(failCreate: true));
    await tester.pumpWidget(testApp(controller));

    await tester.enterText(
      find.byKey(const Key('url-field')),
      'https://example.com/dismissible-error',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('shorten-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('api-error-dismiss-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('api-error-dismiss-button')));
    await tester.pump();
    expect(find.byKey(const Key('api-error-panel')), findsNothing);
    expect(controller.errorMessage, isNull);

    await tester.tap(find.byKey(const Key('shorten-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('api-error-panel')), findsOneWidget);
  });

  testWidgets(
    'failed request retries current values and replaces error with result',
    (tester) async {
      final repository = FakeLinkRepository(failuresBeforeSuccess: 1);
      final controller = AppController(repository);
      await tester.pumpWidget(testApp(controller));

      await tester.enterText(
        find.byKey(const Key('url-field')),
        'https://example.com/first-value',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('shorten-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('api-error-panel')), findsOneWidget);
      expect(find.byKey(const Key('result-card')), findsNothing);

      const currentValue = 'https://example.com/current-value';
      await tester.enterText(find.byKey(const Key('url-field')), currentValue);
      await tester.pump();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(repository.requestedUrls, [
        'https://example.com/first-value',
        currentValue,
      ]);
      expect(find.byKey(const Key('api-error-panel')), findsNothing);
      expect(find.byKey(const Key('result-card')), findsOneWidget);
      expect(controller.errorMessage, isNull);
      expect(controller.lastCreated, isNotNull);
    },
  );

  testWidgets('home layout renders on narrow and wide screens', (tester) async {
    final controller = AppController(FakeLinkRepository());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpWidget(testApp(controller));
    expect(tester.takeException(), isNull);
    expect(find.text('Shortly'), findsNWidgets(2));

    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('shorten-button')), findsOneWidget);
  });

  for (final width in [320.0, 375.0, 390.0, 430.0, 768.0, 1024.0, 1440.0]) {
    testWidgets('successful result has no overflow at ${width.toInt()}px', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 1000);
      final controller = AppController(FakeLinkRepository());

      await tester.pumpWidget(testApp(controller));
      await tester.enterText(
        find.byKey(const Key('url-field')),
        'https://example.com/a/long/path?viewport=$width',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('shorten-button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('result-card')), findsOneWidget);
      expect(find.byKey(const Key('api-error-panel')), findsNothing);
    });
  }

  testWidgets('history save warning is non-blocking and keeps result', (
    tester,
  ) async {
    final controller = AppController(FakeLinkRepository(failSaveCreated: true));
    await tester.pumpWidget(testApp(controller));

    await tester.enterText(
      find.byKey(const Key('url-field')),
      'https://example.com/history-warning',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('shorten-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('result-card')), findsOneWidget);
    expect(find.byKey(const Key('history-save-warning')), findsOneWidget);
    expect(find.byKey(const Key('api-error-panel')), findsNothing);
  });
}
