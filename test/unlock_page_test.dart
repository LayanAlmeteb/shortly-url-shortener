import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_shortener/app.dart';
import 'package:url_shortener/controllers/app_controller.dart';
import 'package:url_shortener/screens/unlock_page.dart';
import 'package:url_shortener/services/api_service.dart';
import 'package:url_shortener/theme/app_theme.dart';
import 'package:url_shortener/utils/password_verifier.dart';

import 'helpers/fake_repository.dart';

Widget unlockApp({
  required ApiService api,
  String? code = 'AbCdEf123456',
  DestinationLauncher? launcher,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: UnlockPage(api: api, code: code, destinationLauncher: launcher),
  );
}

void main() {
  testWidgets('cold start routes /unlock query parameters to UnlockPage', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.defaultRouteNameTestValue = '/unlock?code=AbCdEf123456';
    addTearDown(dispatcher.clearDefaultRouteNameTestValue);
    final api = SupabaseApiService.withInvoker(
      (
        function, {
        required HttpMethod method,
        Map<String, dynamic>? body,
        Map<String, String>? queryParameters,
      }) => throw StateError('not called'),
    );
    final controller = AppController(FakeLinkRepository());

    await tester.pumpWidget(UrlShortenerApp(controller: controller, api: api));
    await tester.pumpAndSettle();

    expect(find.byType(UnlockPage), findsOneWidget);
    expect(find.byKey(const Key('unlock-password-field')), findsOneWidget);
  });

  testWidgets('app routes /unlock query parameters to UnlockPage', (
    tester,
  ) async {
    final api = SupabaseApiService.withInvoker(
      (
        function, {
        required HttpMethod method,
        Map<String, dynamic>? body,
        Map<String, String>? queryParameters,
      }) => throw StateError('not called'),
    );
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(UrlShortenerApp(controller: controller, api: api));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('/unlock?code=AbCdEf123456');
    await tester.pumpAndSettle();

    expect(find.byType(UnlockPage), findsOneWidget);
    expect(find.byKey(const Key('unlock-password-field')), findsOneWidget);
  });

  testWidgets('missing code displays an invalid-link state', (tester) async {
    final api = SupabaseApiService.withInvoker(
      (
        function, {
        required HttpMethod method,
        Map<String, dynamic>? body,
        Map<String, String>? queryParameters,
      }) => throw StateError('API must not be called'),
    );

    await tester.pumpWidget(unlockApp(api: api, code: null));

    expect(find.text('Password required'), findsOneWidget);
    expect(
      find.text('This unlock link is invalid or incomplete.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('unlock-password-field')), findsNothing);
  });

  for (final invalidCode in [
    'AbCdEf12345',
    'AbCdEf1234567',
    'AbCdEf_23456',
    'AbCdEf-23456',
    'AbCdEf!23456',
  ]) {
    testWidgets('noncanonical code $invalidCode displays invalid-link state', (
      tester,
    ) async {
      final api = SupabaseApiService.withInvoker(
        (
          function, {
          required HttpMethod method,
          Map<String, dynamic>? body,
          Map<String, String>? queryParameters,
        }) => throw StateError('API must not be called'),
      );

      await tester.pumpWidget(unlockApp(api: api, code: invalidCode));

      expect(
        find.text('This unlock link is invalid or incomplete.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('unlock-password-field')), findsNothing);
    });
  }

  testWidgets('empty password shows validation without an API request', (
    tester,
  ) async {
    var calls = 0;
    final api = SupabaseApiService.withInvoker((
      function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    }) async {
      calls++;
      throw StateError('API must not be called');
    });
    await tester.pumpWidget(unlockApp(api: api));

    await tester.tap(find.byKey(const Key('unlock-continue-button')));
    await tester.pump();

    expect(find.text('Enter a password.'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('incorrect password shows a retryable error', (tester) async {
    var calls = 0;
    final api = SupabaseApiService.withInvoker((
      function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    }) async {
      calls++;
      return const EdgeFunctionResult(
        status: 401,
        data: {'success': false, 'message': 'Incorrect password.'},
      );
    });
    await tester.pumpWidget(unlockApp(api: api));
    await tester.enterText(
      find.byKey(const Key('unlock-password-field')),
      'wrong-password',
    );

    await tester.tap(find.byKey(const Key('unlock-continue-button')));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(find.text('Incorrect password. Please try again.'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('unlock-continue-button')),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('rate-limit error remains clear and retryable', (tester) async {
    final api = SupabaseApiService.withInvoker((
      function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    }) async {
      return const EdgeFunctionResult(
        status: 429,
        data: {
          'success': false,
          'message':
              'Too many password attempts. Please wait a minute and retry.',
        },
      );
    });
    await tester.pumpWidget(unlockApp(api: api));
    await tester.enterText(
      find.byKey(const Key('unlock-password-field')),
      'wrong-password',
    );

    await tester.tap(find.byKey(const Key('unlock-continue-button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Too many password attempts. Please wait a minute and retry.'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('unlock-continue-button')),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('correct password hashes and navigates the current destination', (
    tester,
  ) async {
    Map<String, dynamic>? capturedBody;
    Uri? launched;
    final api = SupabaseApiService.withInvoker((
      function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    }) async {
      capturedBody = body;
      return const EdgeFunctionResult(
        status: 200,
        data: {'success': true, 'destination': 'https://example.com/protected'},
      );
    });
    await tester.pumpWidget(
      unlockApp(
        api: api,
        launcher: (destination) async {
          launched = destination;
          return true;
        },
      ),
    );
    await tester.enterText(
      find.byKey(const Key('unlock-password-field')),
      'correct-password',
    );

    await tester.tap(find.byKey(const Key('unlock-continue-button')));
    await tester.pumpAndSettle();

    expect(capturedBody, {
      'code': 'AbCdEf123456',
      'password_verifier': PasswordVerifier.create('correct-password'),
    });
    expect(launched, Uri.parse('https://example.com/protected'));
  });

  testWidgets('unlock form does not overflow on a 320px viewport', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    final api = SupabaseApiService.withInvoker(
      (
        function, {
        required HttpMethod method,
        Map<String, dynamic>? body,
        Map<String, String>? queryParameters,
      }) => throw StateError('not called'),
    );

    await tester.pumpWidget(unlockApp(api: api));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('unlock-continue-button')), findsOneWidget);
  });
}
