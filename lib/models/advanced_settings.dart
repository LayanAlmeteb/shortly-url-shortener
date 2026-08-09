enum ExpirationPreset {
  oneHour('1 hour'),
  oneDay('24 hours'),
  sevenDays('7 days'),
  thirtyDays('30 days'),
  custom('Custom date and time');

  const ExpirationPreset(this.label);
  final String label;

  DateTime? expirationFrom(DateTime now, DateTime? customDate) {
    return switch (this) {
      ExpirationPreset.oneHour => now.add(const Duration(hours: 1)),
      ExpirationPreset.oneDay => now.add(const Duration(days: 1)),
      ExpirationPreset.sevenDays => now.add(const Duration(days: 7)),
      ExpirationPreset.thirtyDays => now.add(const Duration(days: 30)),
      ExpirationPreset.custom => customDate,
    };
  }
}

class AdvancedSettings {
  const AdvancedSettings({
    this.passwordEnabled = false,
    this.expirationEnabled = false,
    this.expirationPreset = ExpirationPreset.sevenDays,
    this.customExpiration,
    this.clickLimitEnabled = false,
    this.maxClicks,
  });

  final bool passwordEnabled;
  final bool expirationEnabled;
  final ExpirationPreset expirationPreset;
  final DateTime? customExpiration;
  final bool clickLimitEnabled;
  final int? maxClicks;

  DateTime? get expiresAt => expirationEnabled
      ? expirationPreset.expirationFrom(DateTime.now(), customExpiration)
      : null;

  Map<String, dynamic> toApiJson() => {
    'expires_at': expiresAt?.toUtc().toIso8601String(),
    'max_clicks': clickLimitEnabled ? maxClicks : null,
  };
}
