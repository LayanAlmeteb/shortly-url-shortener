import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/short_link.dart';
import '../theme/app_theme.dart';
import '../utils/link_actions.dart';
import 'qr_dialog.dart';

enum HistoryAction { refresh, disable, reactivate, delete }

class HistoryLinkCard extends StatelessWidget {
  const HistoryLinkCard({
    super.key,
    required this.link,
    required this.onAction,
  });

  final ShortLink link;
  final ValueChanged<HistoryAction> onAction;

  Color _statusColor() => switch (link.status) {
    LinkStatus.active => AppColors.success,
    LinkStatus.disabled => AppColors.warning,
    LinkStatus.expired => AppColors.warning,
    LinkStatus.limitReached => AppColors.warning,
  };

  @override
  Widget build(BuildContext context) {
    final format = DateFormat("MMM d, y 'at' h:mm a");
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    link.shortUrl,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                PopupMenuButton<HistoryAction>(
                  tooltip: 'Link actions',
                  onSelected: onAction,
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: HistoryAction.refresh,
                      child: Text('Refresh status'),
                    ),
                    if (link.status == LinkStatus.disabled)
                      const PopupMenuItem(
                        value: HistoryAction.reactivate,
                        child: Text('Reactivate'),
                      )
                    else
                      const PopupMenuItem(
                        value: HistoryAction.disable,
                        child: Text('Disable'),
                      ),
                    const PopupMenuItem(
                      value: HistoryAction.delete,
                      child: Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
            Text(
              link.originalUrl,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Badge(
                  icon: Icons.circle,
                  text: link.status.label,
                  color: _statusColor(),
                ),
                if (link.isPasswordProtected)
                  const _Badge(icon: Icons.lock, text: 'Password protected'),
                _Badge(
                  icon: Icons.ads_click,
                  text: link.maxClicks == null
                      ? 'Clicks: ${link.clickCount}'
                      : 'Clicks: ${link.clickCount} / ${link.maxClicks}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              link.createdAt == null
                  ? 'Creation date unavailable'
                  : 'Created ${format.format(link.createdAt!)}',
            ),
            if (link.expiresAt != null)
              Text('Expires: ${format.format(link.expiresAt!)}'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 4,
              children: [
                IconButton(
                  tooltip: 'Copy',
                  onPressed: () => LinkActions.copy(context, link.shortUrl),
                  icon: const Icon(Icons.copy),
                ),
                IconButton(
                  tooltip: 'Share',
                  onPressed: () => LinkActions.share(link.shortUrl),
                  icon: const Icon(Icons.share),
                ),
                IconButton(
                  tooltip: 'Open',
                  onPressed: () => LinkActions.open(context, link.shortUrl),
                  icon: const Icon(Icons.open_in_new),
                ),
                IconButton(
                  tooltip: 'QR code',
                  onPressed: () => QrDialog.show(context, link.shortUrl),
                  icon: const Icon(Icons.qr_code),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.text,
    this.color = AppColors.navy,
  });
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 5),
            Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
