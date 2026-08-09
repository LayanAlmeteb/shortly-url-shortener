import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const expectedTitle = 'Shortly — Short links. Smarter sharing.';
const expectedDescription =
    'Create short, shareable links with optional expiration, click limits, and password protection.';

void main() {
  test('robots.txt permits crawling and advertises the canonical sitemap', () {
    final robots = File('web/robots.txt');

    expect(robots.existsSync(), isTrue);
    expect(
      robots.readAsStringSync().replaceAll('\r\n', '\n').trim(),
      'User-agent: *\nAllow: /\n\nSitemap: https://tryshortly.pro/sitemap.xml',
    );
  });

  test('sitemap contains only the canonical root and no short-link URLs', () {
    final sitemap = File('web/sitemap.xml');

    expect(sitemap.existsSync(), isTrue);
    final xml = sitemap.readAsStringSync();
    expect(
      xml,
      contains('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'),
    );
    expect(RegExp(r'<loc>[^<]+</loc>').allMatches(xml), hasLength(1));
    expect(xml, contains('<loc>https://tryshortly.pro/</loc>'));
    expect(xml, isNot(contains('#')));
    expect(
      RegExp(
        r'https://tryshortly\.pro/[A-Za-z0-9]{12}(?:<|/|\?|#)',
      ).hasMatch(xml),
      isFalse,
    );
  });

  test('index metadata consistently uses the canonical brand and root URL', () {
    final html = File('web/index.html').readAsStringSync();

    expect(html, contains('<title>$expectedTitle</title>'));
    expect(
      html,
      contains('<meta name="description" content="$expectedDescription">'),
    );
    expect(
      html,
      contains('<link rel="canonical" href="https://tryshortly.pro/">'),
    );
    expect(
      html,
      contains('<meta property="og:title" content="$expectedTitle">'),
    );
    expect(
      html,
      contains(
        '<meta property="og:description" content="$expectedDescription">',
      ),
    );
    expect(html, contains('<meta property="og:site_name" content="Shortly">'));
    expect(
      html,
      contains('<meta property="og:url" content="https://tryshortly.pro/">'),
    );
    expect(html, contains('<meta property="og:type" content="website">'));
    expect(html, contains('<meta name="twitter:card" content="summary">'));
    expect(
      html,
      contains('<meta name="twitter:title" content="$expectedTitle">'),
    );
    expect(
      html,
      contains(
        '<meta name="twitter:description" content="$expectedDescription">',
      ),
    );
    expect(html, isNot(contains('application/ld+json')));
  });

  test('manifest keeps the Shortly identity and accurate description', () {
    final manifest =
        jsonDecode(File('web/manifest.json').readAsStringSync())
            as Map<String, dynamic>;

    expect(manifest['name'], 'Shortly');
    expect(manifest['short_name'], 'Shortly');
    expect(manifest['description'], expectedDescription);
  });
}
