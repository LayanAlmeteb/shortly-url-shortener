import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/support/support_constants.dart';
import 'package:url_shortener/theme/app_theme.dart';
import 'package:url_shortener/widgets/app_footer.dart';

Widget footerApp({FooterExternalLinkLauncher? externalLinkLauncher}) =>
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: AppFooter(externalLinkLauncher: externalLinkLauncher),
        ),
      ),
    );

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('desktop footer keeps all items in a distributed row', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);

    await tester.pumpWidget(footerApp());

    expect(find.byKey(const Key('footer-desktop-row')), findsOneWidget);
    expect(find.byKey(const Key('footer-mobile-wrap')), findsNothing);

    final footer = find.byKey(const Key('website-footer'));
    final rowFinder = find.byKey(const Key('footer-desktop-row'));
    final row = tester.widget<Row>(rowFinder);
    expect(tester.getSize(footer).width, 1440);
    expect(tester.getSize(rowFinder).width, 1344);
    expect(row.mainAxisAlignment, MainAxisAlignment.spaceBetween);
    expect(row.crossAxisAlignment, CrossAxisAlignment.center);
    expect(row.children, hasLength(7));

    final items = [
      find.byKey(const Key('footer-brand')),
      find.byKey(const Key('footer-about-button')),
      find.byKey(const Key('footer-help-button')),
      find.byKey(const Key('footer-privacy-button')),
      find.byKey(const Key('footer-terms-button')),
      find.byKey(const Key('footer-report-abuse-button')),
      find.byKey(const Key('footer-credit')),
    ];
    final centers = items.map(tester.getCenter).toList();
    final yPositions = centers.map((point) => point.dy);
    final yDifference =
        yPositions.reduce((a, b) => a > b ? a : b) -
        yPositions.reduce((a, b) => a < b ? a : b);

    expect(yDifference, lessThanOrEqualTo(1));
    expect(centers.last.dx - centers.first.dx, greaterThan(1100));
    for (var index = 1; index < centers.length; index++) {
      expect(centers[index].dx - centers[index - 1].dx, greaterThan(100));
    }
  });

  testWidgets('mobile footer wraps without exposing the contact email', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);

    await tester.pumpWidget(footerApp());

    expect(find.byKey(const Key('footer-mobile-wrap')), findsOneWidget);
    expect(find.byKey(const Key('footer-desktop-row')), findsNothing);
    expect(find.text('Shortly'), findsOneWidget);
    expect(find.text('About'), findsOneWidget);
    expect(find.text('Help & Support'), findsOneWidget);
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('Terms'), findsOneWidget);
    expect(find.text('Report Abuse'), findsOneWidget);
    expect(find.text('Made by Layan · '), findsOneWidget);
    expect(find.text('@layanitt'), findsOneWidget);
    expect(find.textContaining(SupportConstants.email), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('creator handle is the only external credit link', (
    tester,
  ) async {
    Uri? launchedUri;
    String? windowName;
    await tester.pumpWidget(
      footerApp(
        externalLinkLauncher: (uri, {webOnlyWindowName}) async {
          launchedUri = uri;
          windowName = webOnlyWindowName;
          return true;
        },
      ),
    );

    await tester.tap(find.byKey(const Key('footer-creator-link-button')));
    await tester.pump();

    expect(launchedUri, Uri.parse('https://x.com/layanitt'));
    expect(windowName, '_blank');
    expect(find.text('@layanitt'), findsOneWidget);
    expect(find.text('Made by Layan · '), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('footer-credit')),
        matching: find.byKey(const Key('footer-creator-link')),
      ),
      findsOneWidget,
    );
  });
}
