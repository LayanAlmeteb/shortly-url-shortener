import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_shortener/models/short_link.dart';
import 'package:url_shortener/widgets/link_result_card.dart';

Widget _app(ShortLink link) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: LinkResultCard(link: link, onClear: () {}),
    ),
  ),
);

ShortLink _link(String shortUrl) => ShortLink(
  id: 'responsive-id',
  shortCode: 'AbCdEf123456',
  originalUrl: 'https://example.com/a/very/long/source/path',
  shortUrl: shortUrl,
  createdAt: DateTime.utc(2026, 8, 6),
);

void main() {
  testWidgets('result card has no overflow at required viewport widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final width in [320.0, 375.0, 768.0, 1200.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        _app(_link('https://short.example/AbCdEf123456')),
      );
      await tester.pump();

      expect(tester.takeException(), isNull, reason: 'viewport width $width');
      for (final label in ['Copy', 'Share', 'Open', 'QR code', 'Clear']) {
        expect(find.text(label), findsOneWidget);
      }
    }
  });

  testWidgets('narrow actions wrap and long short URL does not overflow', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 900);
    final longUrl =
        'https://example.supabase.co/functions/v1/resolve/'
        'AbCdEf123456-with-an-intentionally-long-suffix-for-layout-testing';

    await tester.pumpWidget(_app(_link(longUrl)));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text(longUrl), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Clear')).dy,
      greaterThan(tester.getTopLeft(find.text('Copy')).dy),
    );
  });

  testWidgets('QR action opens a rendered dialog without layout exceptions', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_link('https://short.example/AbCdEf123456')));

    await tester.tap(find.text('QR code'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });
}
