import 'dart:async';

import 'package:cloudflare_turnstile/cloudflare_turnstile.dart';

import 'api_service.dart';

abstract interface class TurnstileTokenProvider {
  Future<String> token();
}

class CloudflareTurnstileTokenProvider implements TurnstileTokenProvider {
  const CloudflareTurnstileTokenProvider({required this.siteKey});

  final String siteKey;

  @override
  Future<String> token() async {
    if (siteKey.trim().isEmpty) {
      throw const AppException(
        'Security verification is not configured. Please try again later.',
      );
    }

    final turnstile = CloudflareTurnstile.invisible(
      siteKey: siteKey.trim(),
      action: 'create_link',
      baseUrl: 'https://tryshortly.pro',
    );
    try {
      final token = await turnstile.getToken().timeout(
        const Duration(seconds: 30),
      );
      if (token == null || token.isEmpty) {
        throw const AppException('Security verification failed. Please retry.');
      }
      return token;
    } on TimeoutException {
      throw const AppException(
        'Security verification took too long. Please retry.',
      );
    } on TurnstileException {
      throw const AppException('Security verification failed. Please retry.');
    } finally {
      await turnstile.dispose();
    }
  }
}
