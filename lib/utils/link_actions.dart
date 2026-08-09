import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

abstract final class LinkActions {
  static Future<void> copy(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) _message(context, 'Short URL copied.');
  }

  static Future<void> share(String url) async {
    await SharePlus.instance.share(
      ShareParams(text: 'Here is a shortened link: $url'),
    );
  }

  static Future<void> open(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) _message(context, 'Could not open this link.');
    }
  }

  static void _message(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: SnackBarAction(
            label: 'Still having trouble? Contact support',
            textColor: Colors.white,
            onPressed: () => Navigator.pushNamed(context, '/support'),
          ),
        ),
      );
  }
}
