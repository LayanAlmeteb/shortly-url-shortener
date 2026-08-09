abstract final class Validators {
  static const minimumNewPasswordLength = 10;

  static String? url(String value) {
    final input = value.trim();
    if (input.isEmpty) return 'Enter a URL to shorten.';
    final uri = Uri.tryParse(input);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return 'Enter a valid URL beginning with http:// or https://.';
    }
    if (uri.userInfo.isNotEmpty ||
        uri.port != 0 && uri.port != 80 && uri.port != 443) {
      return 'URLs with credentials or non-standard ports are not allowed.';
    }
    final host = uri.host.toLowerCase();
    if (_isUnsafeHost(host)) {
      return 'Local and private network addresses are not allowed.';
    }
    return null;
  }

  static bool _isUnsafeHost(String host) {
    if (host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local') ||
        host.endsWith('.internal') ||
        host == '::1') {
      return true;
    }
    final parts = host.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((part) => part == null)) return false;
    final a = parts[0]!;
    final b = parts[1]!;
    return a == 0 ||
        a == 10 ||
        a == 127 ||
        (a == 169 && b == 254) ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) ||
        a >= 224;
  }

  static String? password(String value) {
    if (value.isEmpty) return 'Enter a password.';
    if (value.length < 6) return 'Password must be at least 6 characters.';
    return null;
  }

  static String? newPassword(String value) {
    if (value.isEmpty) return 'Enter a password.';
    if (value.length < minimumNewPasswordLength) {
      return 'Password must be at least 10 characters.';
    }
    return null;
  }

  static String? confirmPassword(String password, String confirmation) {
    final baseError = Validators.password(confirmation);
    if (baseError != null) return baseError;
    if (password != confirmation) return 'Passwords do not match.';
    return null;
  }

  static String? confirmNewPassword(String password, String confirmation) {
    final baseError = Validators.newPassword(confirmation);
    if (baseError != null) return baseError;
    if (password != confirmation) return 'Passwords do not match.';
    return null;
  }

  static String? expiration(DateTime? value, {DateTime? now}) {
    if (value == null) return 'Choose an expiration date and time.';
    if (!value.isAfter(now ?? DateTime.now())) {
      return 'Expiration must be in the future.';
    }
    return null;
  }

  static String? clickLimit(String value) {
    if (value.trim().isEmpty) return 'Enter a maximum click count.';
    if (!RegExp(r'^\d+$').hasMatch(value.trim())) {
      return 'Use a positive whole number.';
    }
    final number = int.tryParse(value.trim());
    if (number == null || number < 1) return 'Click limit must be at least 1.';
    if (number > 1000000) return 'Click limit cannot exceed 1,000,000.';
    return null;
  }
}
