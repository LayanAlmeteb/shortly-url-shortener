abstract final class ShortCode {
  static final RegExp _canonicalPattern = RegExp(r'^[A-Za-z0-9]{12}$');

  static bool isCanonical(String? value) =>
      value != null && _canonicalPattern.hasMatch(value);
}
