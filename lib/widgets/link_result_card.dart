import 'package:flutter/material.dart';

import '../models/short_link.dart';
import '../utils/link_actions.dart';
import 'qr_dialog.dart';

class LinkResultCard extends StatelessWidget {
  const LinkResultCard({super.key, required this.link, required this.onClear});

  final ShortLink link;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('result-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF16794B)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Your short link is ready',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SelectionArea(
              child: Text(
                link.shortUrl,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final actions = [
                  _Action(
                    icon: Icons.copy,
                    label: 'Copy',
                    onTap: () => LinkActions.copy(context, link.shortUrl),
                  ),
                  _Action(
                    icon: Icons.share,
                    label: 'Share',
                    onTap: () => LinkActions.share(link.shortUrl),
                  ),
                  _Action(
                    icon: Icons.open_in_new,
                    label: 'Open',
                    onTap: () => LinkActions.open(context, link.shortUrl),
                  ),
                  _Action(
                    icon: Icons.qr_code,
                    label: 'QR code',
                    onTap: () => QrDialog.show(context, link.shortUrl),
                  ),
                  _Action(icon: Icons.clear, label: 'Clear', onTap: onClear),
                ];
                if (constraints.maxWidth >= 620) {
                  return Wrap(spacing: 8, runSpacing: 8, children: actions);
                }
                final actionWidth = constraints.maxWidth < 260
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 8) / 2;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final action in actions)
                      SizedBox(width: actionWidth, child: action),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
