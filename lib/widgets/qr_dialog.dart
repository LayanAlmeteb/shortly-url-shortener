import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

class QrDialog extends StatelessWidget {
  const QrDialog({super.key, required this.url});
  final String url;

  static Future<void> show(BuildContext context, String url) =>
      showDialog<void>(
        context: context,
        builder: (_) => QrDialog(url: url),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('QR code'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: 'QR code for $url',
              child: SizedBox.square(
                dimension: (MediaQuery.sizeOf(context).width - 80).clamp(
                  120.0,
                  220.0,
                ),
                child: QrImageView(
                  data: url,
                  eyeStyle: const QrEyeStyle(color: Color(0xFF0A2540)),
                  dataModuleStyle: const QrDataModuleStyle(
                    color: Color(0xFF0A2540),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(url, textAlign: TextAlign.center),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
