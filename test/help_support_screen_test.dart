import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/controllers/app_controller.dart';
import 'package:url_shortener/screens/help_support_screen.dart';
import 'package:url_shortener/screens/home_screen.dart';
import 'package:url_shortener/support/support_constants.dart';
import 'package:url_shortener/theme/app_theme.dart';

import 'helpers/fake_repository.dart';

Widget supportApp({
  Future<bool> Function(Uri)? launchEmail,
  Future<void> Function(String)? copyEmail,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: HelpSupportScreen(emailLauncher: launchEmail, emailCopier: copyEmail),
  );
}

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opens Help & Support from the Home screen', (tester) async {
    final controller = AppController(FakeLinkRepository());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HomeScreen(controller: controller),
        routes: {'/support': (_) => const HelpSupportScreen()},
      ),
    );

    await tester.tap(find.byKey(const Key('home-help-support-button')));
    await tester.pumpAndSettle();

    expect(find.text('How can we help?'), findsOneWidget);
    expect(find.text('Quick troubleshooting'), findsOneWidget);
    expect(find.text('Frequently asked questions'), findsOneWidget);
  });

  testWidgets('Contact Support opens the prepared support email', (
    tester,
  ) async {
    Uri? launchedUri;
    await tester.pumpWidget(
      supportApp(
        launchEmail: (uri) async {
          launchedUri = uri;
          return true;
        },
      ),
    );
    final contact = find.byKey(const Key('contact-support-button'));
    await scrollTo(tester, contact);

    await tester.tap(contact);
    await tester.pump();

    expect(launchedUri?.scheme, 'mailto');
    expect(launchedUri?.path, SupportConstants.email);
    expect(
      launchedUri?.queryParameters['subject'],
      SupportConstants.emailSubject,
    );
    expect(launchedUri?.queryParameters['body'], SupportConstants.emailBody);
  });

  testWidgets('Copy email button copies the support address', (tester) async {
    String? copiedEmail;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedEmail =
              (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(supportApp());
    final copyButton = find.byKey(const Key('copy-support-email-button'));
    await scrollTo(tester, copyButton);

    await tester.tap(copyButton);
    await tester.pump();

    expect(copiedEmail, SupportConstants.email);
    expect(find.text('Support email copied.'), findsOneWidget);
  });

  testWidgets('email-launch failure shows a clear fallback', (tester) async {
    await tester.pumpWidget(supportApp(launchEmail: (_) async => false));
    final contact = find.byKey(const Key('contact-support-button'));
    await scrollTo(tester, contact);

    await tester.tap(contact);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('email-launch-failure')), findsOneWidget);
    expect(
      find.text(
        "We couldn't open your email app. Copy the address below and email us when you're ready.",
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('selectable-support-email')), findsOneWidget);
    expect(find.byKey(const Key('copy-support-email-button')), findsOneWidget);
  });

  for (final size in <Size>[
    const Size(320, 700),
    const Size(375, 800),
    const Size(390, 800),
    const Size(430, 900),
    const Size(768, 900),
    const Size(1024, 1000),
    const Size(1440, 1000),
  ]) {
    testWidgets('support layout has no overflow at ${size.width.toInt()}px', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;

      await tester.pumpWidget(supportApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final footer = find.byKey(const Key('website-footer'));
      await scrollTo(tester, footer);
      expect(tester.takeException(), isNull);
      expect(footer, findsOneWidget);
      expect(find.textContaining('Made by Layan'), findsOneWidget);
    });
  }

  testWidgets('support pages keep the navy continuation behind the footer', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1000);

    await tester.pumpWidget(supportApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('website-footer')), findsOneWidget);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppColors.navy,
    );
  });
}
