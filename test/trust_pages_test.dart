import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/screens/help_support_screen.dart';
import 'package:url_shortener/screens/trust_pages.dart';
import 'package:url_shortener/support/support_constants.dart';
import 'package:url_shortener/theme/app_theme.dart';
import 'package:url_shortener/widgets/app_footer.dart';

Widget footerRoutingApp() => MaterialApp(
  theme: AppTheme.light,
  home: const Scaffold(body: AppFooter()),
  routes: {
    '/about': (_) => const AboutShortlyScreen(),
    '/support': (_) => const HelpSupportScreen(),
    '/privacy': (_) => const PrivacyPolicyScreen(),
    '/terms': (_) => const TermsAcceptableUseScreen(),
    '/report-abuse': (_) => const ReportAbuseScreen(),
  },
);

Widget pageApp(Widget page) => MaterialApp(
  theme: AppTheme.light,
  home: page,
  routes: {
    '/about': (_) => const AboutShortlyScreen(),
    '/support': (_) => const HelpSupportScreen(),
    '/privacy': (_) => const PrivacyPolicyScreen(),
    '/terms': (_) => const TermsAcceptableUseScreen(),
    '/report-abuse': (_) => const ReportAbuseScreen(),
  },
);

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('About footer link navigates to About Shortly', (tester) async {
    await tester.pumpWidget(footerRoutingApp());

    await tester.tap(find.byKey(const Key('footer-about-button')));
    await tester.pumpAndSettle();

    expect(find.byType(AboutShortlyScreen), findsOneWidget);
    expect(find.text('About Shortly'), findsNWidgets(2));
  });

  testWidgets('Privacy footer link navigates to Privacy Policy', (
    tester,
  ) async {
    await tester.pumpWidget(footerRoutingApp());

    await tester.tap(find.byKey(const Key('footer-privacy-button')));
    await tester.pumpAndSettle();

    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
    expect(find.text('Privacy Policy'), findsNWidgets(2));
  });

  testWidgets('Terms footer link navigates to Terms & Acceptable Use', (
    tester,
  ) async {
    await tester.pumpWidget(footerRoutingApp());

    await tester.tap(find.byKey(const Key('footer-terms-button')));
    await tester.pumpAndSettle();

    expect(find.byType(TermsAcceptableUseScreen), findsOneWidget);
    expect(find.text('Terms & Acceptable Use'), findsNWidgets(2));
  });

  testWidgets('Report Abuse footer link navigates to Report Abuse', (
    tester,
  ) async {
    await tester.pumpWidget(footerRoutingApp());

    await tester.tap(find.byKey(const Key('footer-report-abuse-button')));
    await tester.pumpAndSettle();

    expect(find.byType(ReportAbuseScreen), findsOneWidget);
    expect(find.text('Report Abuse'), findsNWidgets(3));
  });

  testWidgets('Help & Support footer link still opens existing content', (
    tester,
  ) async {
    await tester.pumpWidget(footerRoutingApp());

    await tester.tap(find.byKey(const Key('footer-help-button')));
    await tester.pumpAndSettle();

    expect(find.byType(HelpSupportScreen), findsOneWidget);
    expect(find.text('How can we help?'), findsOneWidget);
  });

  testWidgets('About page contains only factual service and trust details', (
    tester,
  ) async {
    await tester.pumpWidget(pageApp(const AboutShortlyScreen()));

    expect(find.textContaining('URL-shortening service'), findsOneWidget);
    expect(find.textContaining('short, shareable links'), findsOneWidget);
    expect(find.textContaining('optional expiration'), findsOneWidget);
    expect(find.textContaining('click limits'), findsOneWidget);
    expect(find.textContaining('password protection'), findsOneWidget);
    expect(
      find.textContaining('safeguards intended to reduce abuse'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Malicious or abusive use is prohibited'),
      findsOneWidget,
    );
    expect(find.textContaining('Terms & Acceptable Use'), findsOneWidget);
    expect(find.textContaining('Report Abuse page'), findsOneWidget);
    expect(find.text(SupportConstants.email), findsOneWidget);
    expect(find.textContaining('guaranteed'), findsNothing);
    expect(find.textContaining('certified'), findsNothing);
  });

  testWidgets('Privacy page states only supported data-handling claims', (
    tester,
  ) async {
    await tester.pumpWidget(pageApp(const PrivacyPolicyScreen()));

    expect(
      find.textContaining('process and store the destination URL'),
      findsOneWidget,
    );
    expect(find.textContaining('raw password is not stored'), findsOneWidget);
    expect(
      find.textContaining('Shortly does not sell user data'),
      findsOneWidget,
    );
    expect(find.text(SupportConstants.email), findsOneWidget);
  });

  testWidgets('Terms page includes required acceptable-use topics', (
    tester,
  ) async {
    await tester.pumpWidget(pageApp(const TermsAcceptableUseScreen()));

    expect(find.text('Acceptable Use'), findsOneWidget);
    expect(find.textContaining('phishing'), findsOneWidget);
    expect(find.textContaining('abusive redirect chains'), findsOneWidget);
    expect(find.textContaining('Shortly may disable links'), findsOneWidget);
    expect(find.textContaining('does not endorse'), findsOneWidget);
  });

  testWidgets('Report Abuse opens the existing support email with a template', (
    tester,
  ) async {
    Uri? launchedUri;
    await tester.pumpWidget(
      pageApp(
        ReportAbuseScreen(
          emailLauncher: (uri) async {
            launchedUri = uri;
            return true;
          },
        ),
      ),
    );
    final action = find.byKey(const Key('send-abuse-report-button'));
    await scrollTo(tester, action);

    await tester.tap(action);
    await tester.pump();

    expect(launchedUri?.scheme, 'mailto');
    expect(launchedUri?.path, SupportConstants.email);
    expect(launchedUri?.queryParameters['subject'], 'Shortly Abuse Report');
    expect(
      launchedUri?.queryParameters['body'],
      contains('Shortly URL being reported:'),
    );
  });

  testWidgets('Report Abuse warns against sending sensitive credentials', (
    tester,
  ) async {
    await tester.pumpWidget(pageApp(const ReportAbuseScreen()));

    expect(
      find.textContaining(
        'Never send passwords, authentication codes, payment information',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('abuse-support-email')), findsOneWidget);
  });

  for (final page in <({String name, Widget widget})>[
    (name: 'about', widget: const AboutShortlyScreen()),
    (name: 'privacy', widget: const PrivacyPolicyScreen()),
    (name: 'terms', widget: const TermsAcceptableUseScreen()),
    (name: 'report abuse', widget: const ReportAbuseScreen()),
  ]) {
    testWidgets('${page.name} remains usable at 320px', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);

      await tester.pumpWidget(pageApp(page.widget));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final footer = find.byKey(const Key('website-footer'));
      await scrollTo(tester, footer);
      expect(footer, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
