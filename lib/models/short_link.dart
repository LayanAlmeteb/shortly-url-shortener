import '../utils/short_code.dart';

enum LinkStatus { active, disabled, expired, limitReached }

extension LinkStatusLabel on LinkStatus {
  String get label => switch (this) {
    LinkStatus.active => 'Active',
    LinkStatus.disabled => 'Disabled',
    LinkStatus.expired => 'Expired',
    LinkStatus.limitReached => 'Click limit reached',
  };
}

class ShortLink {
  const ShortLink({
    required this.id,
    required this.shortCode,
    required this.originalUrl,
    required this.shortUrl,
    this.createdAt,
    this.updatedAt,
    this.clickCount = 0,
    this.isPasswordProtected = false,
    this.status = LinkStatus.active,
    this.expiresAt,
    this.maxClicks,
  });

  final String id;
  final String shortCode;
  final String originalUrl;
  final String shortUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? expiresAt;
  final int clickCount;
  final int? maxClicks;
  final bool isPasswordProtected;
  final LinkStatus status;

  factory ShortLink.fromJson(Map<String, dynamic> json) {
    return ShortLink(
      id: _requiredString(json, 'id'),
      shortCode: _requiredShortCode(json),
      originalUrl: _requiredString(json, 'original_url'),
      shortUrl: _requiredString(json, 'short_url'),
      createdAt: _requiredDate(json, 'created_at'),
      updatedAt: _requiredDate(json, 'updated_at'),
      expiresAt: _optionalDate(json, 'expires_at'),
      clickCount: _requiredInteger(json, 'click_count'),
      maxClicks: _optionalInteger(json, 'max_clicks'),
      isPasswordProtected: _requiredBoolean(json, 'is_password_protected'),
      status: _statusFromString(_requiredString(json, 'status')),
    );
  }

  /// Reads legacy device history defensively. Runtime state is refreshed from
  /// Supabase before it is treated as current.
  factory ShortLink.fromCacheJson(Map<String, dynamic> json) {
    return ShortLink(
      id: _requiredString(json, 'id'),
      shortCode: _requiredShortCode(json),
      originalUrl: _requiredString(json, 'original_url'),
      shortUrl: _requiredString(json, 'short_url'),
      createdAt: _optionalDate(json, 'created_at'),
      updatedAt: _optionalDate(json, 'updated_at'),
      expiresAt: _optionalDate(json, 'expires_at'),
      clickCount: _optionalInteger(json, 'click_count') ?? 0,
      maxClicks: _optionalInteger(json, 'max_clicks'),
      isPasswordProtected:
          _optionalBoolean(json, 'is_password_protected') ?? false,
      status: _statusFromString(_optionalString(json, 'status') ?? 'active'),
    );
  }

  ShortLink withCachedMetadataFallback(ShortLink cached) => ShortLink(
    id: id,
    shortCode: shortCode,
    originalUrl: originalUrl,
    shortUrl: shortUrl,
    createdAt: createdAt ?? cached.createdAt,
    updatedAt: updatedAt ?? cached.updatedAt,
    expiresAt: expiresAt ?? cached.expiresAt,
    clickCount: clickCount,
    maxClicks: maxClicks ?? cached.maxClicks,
    isPasswordProtected: isPasswordProtected || cached.isPasswordProtected,
    status: status,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'short_code': shortCode,
    'original_url': originalUrl,
    'short_url': shortUrl,
    'created_at': createdAt?.toUtc().toIso8601String(),
    'updated_at': updatedAt?.toUtc().toIso8601String(),
    'expires_at': expiresAt?.toUtc().toIso8601String(),
    'click_count': clickCount,
    'max_clicks': maxClicks,
    'is_password_protected': isPasswordProtected,
    'status': status.name,
  };

  static LinkStatus _statusFromString(String status) => switch (status) {
    'disabled' => LinkStatus.disabled,
    'expired' => LinkStatus.expired,
    'limit_reached' || 'limitReached' => LinkStatus.limitReached,
    'active' => LinkStatus.active,
    _ => throw FormatException('Invalid "status" field.'),
  };

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = _optionalString(json, key);
    if (value != null) return value;
    throw FormatException('Missing or invalid "$key" field.');
  }

  static String _requiredShortCode(Map<String, dynamic> json) {
    final value = _requiredString(json, 'short_code');
    if (ShortCode.isCanonical(value)) return value;
    throw const FormatException('Invalid "short_code" field.');
  }

  static String? _optionalString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is String && value.trim().isNotEmpty) return value;
    throw FormatException('Invalid "$key" field.');
  }

  static bool? _optionalBoolean(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is bool) return value;
    throw FormatException('Invalid "$key" field.');
  }

  static bool _requiredBoolean(Map<String, dynamic> json, String key) {
    final value = _optionalBoolean(json, key);
    if (value != null) return value;
    throw FormatException('Missing or invalid "$key" field.');
  }

  static int? _optionalInteger(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is int) return value;
    if (value is num && value.isFinite && value == value.roundToDouble()) {
      return value.toInt();
    }
    if (value is String) return int.tryParse(value);
    throw FormatException('Invalid "$key" field.');
  }

  static int _requiredInteger(Map<String, dynamic> json, String key) {
    final value = _optionalInteger(json, key);
    if (value != null) return value;
    throw FormatException('Missing or invalid "$key" field.');
  }

  static DateTime? _optionalDate(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is! String) throw FormatException('Invalid "$key" field.');
    final parsed = DateTime.tryParse(value);
    if (parsed == null) throw FormatException('Invalid "$key" field.');
    return parsed.toLocal();
  }

  static DateTime _requiredDate(Map<String, dynamic> json, String key) {
    final value = _optionalDate(json, key);
    if (value != null) return value;
    throw FormatException('Missing or invalid "$key" field.');
  }
}
