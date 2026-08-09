import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _firebaseHosting() {
  final root = jsonDecode(File('firebase.json').readAsStringSync());
  return Map<String, dynamic>.from(root['hosting'] as Map);
}

Map<String, String> _edgeFunctionEnvironment() {
  return {
    for (final line in File('supabase/.env.example').readAsLinesSync())
      if (line.isNotEmpty && !line.startsWith('#') && line.contains('='))
        line.substring(0, line.indexOf('=')): line.substring(
          line.indexOf('=') + 1,
        ),
  };
}

void main() {
  test('browser configuration exposes only the public Turnstile site key', () {
    final clientEnvironment = File('.env.example').readAsStringSync();
    expect(clientEnvironment, contains('TURNSTILE_SITE_KEY='));
    expect(clientEnvironment, isNot(contains('TURNSTILE_SECRET_KEY')));
    expect(
      File('lib/main.dart').readAsStringSync(),
      isNot(contains('TURNSTILE_SECRET_KEY')),
    );
  });

  group('Firebase Hosting short-link redirect', () {
    final hosting = _firebaseHosting();
    final redirects = List<Map<String, dynamic>>.from(
      (hosting['redirects'] as List).map(
        (redirect) => Map<String, dynamic>.from(redirect as Map),
      ),
    );
    final redirect = redirects.single;
    final pattern = RegExp(redirect['regex'] as String);

    test('stays aligned with the database short-code generator', () {
      final migration = File(
        'supabase/migrations/202608060001_initial_schema.sql',
      ).readAsStringSync();
      final canonicalConstraintMigration = File(
        'supabase/migrations/202608100001_canonical_short_codes.sql',
      ).readAsStringSync();
      final generator = RegExp(
        r"select\s+substr\(\s+translate\(encode\(gen_random_bytes\(12\),\s*"
        r"'base64'\),\s*'\+/=',\s*'xyz'\),\s*1,\s*12\s*\);",
        multiLine: true,
      );

      expect(migration, matches(generator));
      expect(
        canonicalConstraintMigration,
        contains("check (short_code ~ '^[A-Za-z0-9]{12}\$')"),
      );
      expect(redirect['regex'], r'^/([A-Za-z0-9]{12})$');
    });

    test('matches exactly the generated short-code format', () {
      expect(pattern.hasMatch('/AbCdEf123456'), isTrue);
      expect(pattern.hasMatch('/abcdefghijkl'), isTrue);
      expect(pattern.hasMatch('/012345678901'), isTrue);

      expect(pattern.hasMatch('/AbCdEf12345'), isFalse);
      expect(pattern.hasMatch('/AbCdEf1234567'), isFalse);
      expect(pattern.hasMatch('/AbCdEf_23456'), isFalse);
      expect(pattern.hasMatch('/AbCdEf-23456'), isFalse);
      expect(pattern.hasMatch('/nested/AbCdEf123456'), isFalse);
      expect(pattern.hasMatch('/AbCdEf123456/'), isFalse);
    });

    test('does not intercept the app shell, assets, or client-side routes', () {
      for (final path in [
        '/',
        '/manifest.json',
        '/flutter.js',
        '/main.dart.js',
        '/favicon.png',
        '/icons/Icon-192.png',
        '/assets/AssetManifest.bin.json',
        '/#/history',
        '/#/support',
        '/#/unlock?code=AbCdEf123456',
        '/#/link-status?reason=expired',
      ]) {
        expect(pattern.hasMatch(path), isFalse, reason: path);
      }
    });

    test(
      'temporarily redirects the captured code to the existing resolver',
      () {
        expect(redirect['type'], 302);
        expect(
          redirect['destination'],
          'https://buvewplxpkbskdtfesns.supabase.co/'
          'functions/v1/resolve/:1',
        );
        expect(hosting['rewrites'], [
          {'source': '**', 'destination': '/index.html'},
        ]);
      },
    );

    test('prevents caching of the public short-code redirect', () {
      final headerRules = List<Map<String, dynamic>>.from(
        (hosting['headers'] as List).map(
          (rule) => Map<String, dynamic>.from(rule as Map),
        ),
      );
      final rule = headerRules.singleWhere(
        (candidate) => candidate['regex'] == r'^/([A-Za-z0-9]{12})$',
      );

      expect(headerRules.first, same(rule));
      expect(rule['regex'], r'^/([A-Za-z0-9]{12})$');
      expect(rule['headers'], [
        {'key': 'Cache-Control', 'value': 'no-store'},
      ]);
    });
  });

  group('Firebase Hosting browser security headers', () {
    final hosting = _firebaseHosting();
    final headerRules = List<Map<String, dynamic>>.from(
      (hosting['headers'] as List).map(
        (rule) => Map<String, dynamic>.from(rule as Map),
      ),
    );
    final securityRule = headerRules.singleWhere(
      (candidate) => candidate['regex'] == r'^.*$',
    );
    final headers = {
      for (final header in securityRule['headers'] as List)
        (header as Map)['key'] as String: header['value'] as String,
    };

    test('applies the baseline hardening policy to every frontend path', () {
      expect(headerRules.last, same(securityRule));
      expect(headers['X-Content-Type-Options'], 'nosniff');
      expect(headers['Referrer-Policy'], 'strict-origin-when-cross-origin');
      expect(
        headers['Permissions-Policy'],
        'camera=(), microphone=(), geolocation=()',
      );
      expect(headers['X-Frame-Options'], 'DENY');
    });

    test('CSP permits only the current Flutter web dependencies', () {
      expect(
        headers['Content-Security-Policy'],
        "default-src 'self'; base-uri 'self'; object-src 'none'; "
        "frame-ancestors 'none'; script-src 'self' 'wasm-unsafe-eval' "
        'https://www.gstatic.com https://challenges.cloudflare.com; '
        "style-src 'self' 'unsafe-inline'; font-src 'self' data: "
        'https://fonts.gstatic.com; img-src \'self\' data: blob:; '
        "connect-src 'self' "
        'https://buvewplxpkbskdtfesns.supabase.co '
        'https://www.gstatic.com https://fonts.gstatic.com '
        'https://challenges.cloudflare.com; '
        'frame-src https://challenges.cloudflare.com; '
        "worker-src 'self' blob:; manifest-src 'self'; "
        "form-action 'self'",
      );
    });
  });

  group('production Edge Function URLs', () {
    final environment = _edgeFunctionEnvironment();

    test('generated public URLs use the custom domain', () {
      final base = environment['PUBLIC_SHORT_BASE_URL']!.replaceFirst(
        RegExp(r'/$'),
        '',
      );
      expect('$base/AbCdEf123456', 'https://tryshortly.pro/AbCdEf123456');
    });

    test('protected links redirect to the Shortly unlock page', () {
      final frontend = environment['FRONTEND_URL']!.replaceFirst(
        RegExp(r'[/#?]+$'),
        '',
      );
      expect(
        '$frontend/#/unlock?code=AbCdEf123456',
        'https://tryshortly.pro/#/unlock?code=AbCdEf123456',
      );
    });
  });

  test('resolver preserves GET path-code and redirect behavior', () {
    final resolver = File(
      'supabase/functions/resolve/index.ts',
    ).readAsStringSync();

    expect(resolver, contains('pathname.split("/").filter(Boolean).at(-1)'));
    expect(
      resolver,
      contains('if (request.method !== "GET" && request.method !== "POST")'),
    );
    expect(
      resolver,
      matches(
        RegExp(
          r'return request\.method === "POST"\s*'
          r'\? jsonResponse\(\{ success: true, destination \}\)\s*'
          r': redirectResponse\(destination\);',
          multiLine: true,
        ),
      ),
    );
    expect(
      resolver,
      matches(
        RegExp(
          r'case "password_required":[\s\S]*?unlockLocation\(code\)'
          r'[\s\S]*?return redirectResponse\(location\);',
        ),
      ),
    );
    expect(resolver, contains('"cache-control": "no-store"'));
    expect(
      RegExp(
        r'admin\.rpc\(\s*"inspect_short_link"',
      ).allMatches(resolver).length,
      1,
    );
    expect(
      RegExp(
        r'admin\.rpc\(\s*"consume_short_link_validated"',
      ).allMatches(resolver).length,
      1,
    );
    expect(
      resolver.indexOf('"inspect_short_link"'),
      lessThan(resolver.indexOf('normalizedDestination(storedDestination)')),
    );
    expect(
      resolver.indexOf('normalizedDestination(storedDestination)'),
      lessThan(resolver.indexOf('"consume_short_link_validated"')),
    );
    expect(
      resolver.indexOf('"consume_short_link_validated"'),
      lessThan(resolver.indexOf('redirectResponse(destination)')),
    );
  });

  test('two-stage resolution RPCs preserve locking and service-role access', () {
    final migration = File(
      'supabase/migrations/202608100002_two_stage_resolution.sql',
    ).readAsStringSync();

    expect(
      migration,
      contains('create or replace function public.inspect_short_link'),
    );
    expect(
      migration,
      contains(
        'create or replace function public.consume_short_link_validated',
      ),
    );
    expect(migration, contains('for update;'));
    expect(
      migration.indexOf('for update;'),
      lessThan(migration.indexOf('is distinct from p_expected_destination')),
    );
    expect(
      migration.indexOf('is distinct from p_expected_destination'),
      lessThan(migration.indexOf('set click_count = click_count + 1')),
    );
    expect(
      migration,
      contains('revoke all on function public.inspect_short_link(text, text)'),
    );
    expect(
      migration,
      contains(
        'revoke all on function public.consume_short_link_validated(text, text, text)',
      ),
    );
    expect(
      migration,
      contains(
        'grant execute on function public.inspect_short_link(text, text)',
      ),
    );
    expect(
      migration,
      contains(
        'grant execute on function public.consume_short_link_validated(text, text, text)',
      ),
    );
    expect(
      migration,
      isNot(contains('drop function public.consume_short_link')),
    );
  });

  test('manage/status uses the owner-scoped database RPC', () {
    final manager = File(
      'supabase/functions/manage-link/index.ts',
    ).readAsStringSync();
    final sharedHttp = File(
      'supabase/functions/_shared/http.ts',
    ).readAsStringSync();

    expect(manager, contains('admin.rpc("manage_short_link_secure"'));
    expect(manager, contains('p_owner_id: user.id'));
    expect(manager, contains('p_link_id: id'));
    expect(sharedHttp, contains('headers.set("cache-control", "no-store")'));
  });
}
