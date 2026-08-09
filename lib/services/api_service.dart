import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/advanced_settings.dart';
import '../models/short_link.dart';
import '../utils/short_code.dart';

class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

typedef SafeApiLogger = void Function(String message);

void _defaultSafeApiLogger(String message) {
  debugPrint('[UrlShortenerApi] $message');
}

class EdgeFunctionResult {
  const EdgeFunctionResult({required this.status, required this.data});

  final int status;
  final dynamic data;
}

typedef EdgeFunctionInvoker =
    Future<EdgeFunctionResult> Function(
      String function, {
      required HttpMethod method,
      Map<String, dynamic>? body,
      Map<String, String>? queryParameters,
    });

abstract interface class ApiService {
  Future<ShortLink> createLink({
    required String originalUrl,
    required AdvancedSettings settings,
    String? passwordVerifier,
    String? newPassword,
    String? turnstileToken,
  });
  Future<ShortLink> fetchStatus(String id);
  Future<ShortLink> setActive(String id, {required bool active});
  Future<void> deleteLink(String id);
  Future<Uri> unlockLink({
    required String code,
    required String passwordVerifier,
  });
}

class SupabaseApiService implements ApiService {
  SupabaseApiService(SupabaseClient client, {SafeApiLogger? logger})
    : _client = client,
      _invoker = null,
      _logger = logger ?? _defaultSafeApiLogger;

  @visibleForTesting
  SupabaseApiService.withInvoker(
    EdgeFunctionInvoker invoker, {
    SafeApiLogger? logger,
  }) : _client = null,
       _invoker = invoker,
       _logger = logger ?? _defaultSafeApiLogger;

  final SupabaseClient? _client;
  final EdgeFunctionInvoker? _invoker;
  final SafeApiLogger _logger;

  @override
  Future<ShortLink> createLink({
    required String originalUrl,
    required AdvancedSettings settings,
    String? passwordVerifier,
    String? newPassword,
    String? turnstileToken,
  }) async {
    final payload = {
      'original_url': originalUrl.trim(),
      ...settings.toApiJson(),
      'password_verifier': passwordVerifier,
      'new_password': newPassword,
      'turnstile_token': turnstileToken,
    };
    return _invokeLink('create-link', body: payload);
  }

  @override
  Future<ShortLink> fetchStatus(String id) =>
      _invokeLink('manage-link', method: HttpMethod.get, query: {'id': id});

  @override
  Future<ShortLink> setActive(String id, {required bool active}) => _invokeLink(
    'manage-link',
    method: HttpMethod.patch,
    body: {'id': id, 'action': active ? 'reactivate' : 'disable'},
  );

  @override
  Future<void> deleteLink(String id) async {
    await _invoke('manage-link', method: HttpMethod.delete, body: {'id': id});
  }

  @override
  Future<Uri> unlockLink({
    required String code,
    required String passwordVerifier,
  }) async {
    if (!ShortCode.isCanonical(code)) {
      throw const AppException('This unlock link is invalid or incomplete.');
    }
    final data = await _invoke(
      'resolve',
      body: {'code': code, 'password_verifier': passwordVerifier},
      requiresSession: false,
    );
    if (data['success'] != true || data['destination'] is! String) {
      throw AppException(
        data['message'] as String? ?? 'The link could not be unlocked.',
      );
    }
    final destination = Uri.tryParse(data['destination'] as String);
    if (destination == null ||
        !destination.hasAuthority ||
        (destination.scheme != 'http' && destination.scheme != 'https') ||
        destination.userInfo.isNotEmpty) {
      throw const AppException('The destination URL is invalid.');
    }
    return destination;
  }

  Future<ShortLink> _invokeLink(
    String function, {
    HttpMethod method = HttpMethod.post,
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    try {
      final data = await _invoke(
        function,
        method: method,
        body: body,
        query: query,
      );
      final linkJson = _asStringMap(
        data['link'],
        'Missing or invalid "link" response object.',
      );
      return ShortLink.fromJson(linkJson);
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      _logParsingError(function, error, stackTrace);
      throw const AppException(
        'The link was created, but its response could not be read. Please refresh your history.',
      );
    }
  }

  Future<Map<String, dynamic>> _invoke(
    String function, {
    HttpMethod method = HttpMethod.post,
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool requiresSession = true,
  }) async {
    try {
      final client = _client;
      if (requiresSession &&
          client != null &&
          client.auth.currentSession == null) {
        await client.auth.signInAnonymously().timeout(
          const Duration(seconds: 15),
        );
      }
      final EdgeFunctionResult response;
      if (_invoker case final invoker?) {
        response = await invoker(
          function,
          method: method,
          body: body,
          queryParameters: query,
        ).timeout(const Duration(seconds: 15));
      } else {
        final rawResponse = await client!.functions
            .invoke(
              function,
              method: method,
              body: body,
              queryParameters: query,
            )
            .timeout(const Duration(seconds: 15));
        response = EdgeFunctionResult(
          status: rawResponse.status,
          data: rawResponse.data,
        );
      }

      _logger('function=$function response_status=${response.status}');
      final raw = response.data;
      final data = raw is String ? jsonDecode(raw) : raw;
      final json = _asStringMap(data, 'Response body is not a JSON object.');
      _logger(
        'function=$function response_data_keys=${json.keys.toList(growable: false)}',
      );
      if (response.status < 200 || response.status >= 300) {
        throw AppException(
          json['message'] as String? ?? 'The request could not be completed.',
        );
      }
      return json;
    } on TimeoutException {
      throw const AppException(
        'The server took too long to respond. Please retry.',
      );
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['message'] is String) {
        throw AppException(details['message'] as String);
      }
      throw const AppException('The server could not complete the request.');
    } on AuthException {
      throw const AppException(
        'A secure session could not be started. Check your connection and retry.',
      );
    } on AppException {
      rethrow;
    } on FormatException catch (error, stackTrace) {
      _logParsingError(function, error, stackTrace);
      throw const AppException('The server returned an invalid response.');
    } catch (error, stackTrace) {
      _logParsingError(function, error, stackTrace);
      throw const AppException('Check your internet connection and try again.');
    }
  }

  Map<String, dynamic> _asStringMap(dynamic value, String errorMessage) {
    if (value is! Map) throw FormatException(errorMessage);
    try {
      return Map<String, dynamic>.from(value);
    } on TypeError {
      throw FormatException(errorMessage);
    }
  }

  void _logParsingError(String function, Object error, StackTrace stackTrace) {
    final details = switch (error) {
      FormatException(:final message) => message,
      TypeError() => error.toString(),
      _ => 'The operation failed before a valid response could be parsed.',
    };
    _logger(
      'function=$function parsing_error_type=${error.runtimeType} '
      'details=$details stack=${stackTrace.toString().split('\n').first}',
    );
  }
}

class UnconfiguredApiService implements ApiService {
  const UnconfiguredApiService();
  Never _missing() => throw const AppException(
    'Supabase is not configured. Copy .env.example to .env and add your project values.',
  );
  @override
  Future<ShortLink> createLink({
    required String originalUrl,
    required AdvancedSettings settings,
    String? passwordVerifier,
    String? newPassword,
    String? turnstileToken,
  }) async => _missing();
  @override
  Future<void> deleteLink(String id) async => _missing();
  @override
  Future<ShortLink> fetchStatus(String id) async => _missing();
  @override
  Future<ShortLink> setActive(String id, {required bool active}) async =>
      _missing();
  @override
  Future<Uri> unlockLink({
    required String code,
    required String passwordVerifier,
  }) async => _missing();
}
