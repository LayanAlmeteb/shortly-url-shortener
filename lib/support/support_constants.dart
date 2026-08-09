abstract final class SupportConstants {
  static const email = 'urlshortnersupport@gmail.com';
  static const emailSubject = 'Shortly Support Request';
  static const emailBody = '''Hello,

Please describe the problem:

Expected behavior:

Browser or device:

Short URL, if relevant:

Additional details:
''';
  static const appVersion = '1.0.0';

  static Uri get emailUri => Uri(
    scheme: 'mailto',
    path: email,
    queryParameters: {'subject': emailSubject, 'body': emailBody},
  );
}
