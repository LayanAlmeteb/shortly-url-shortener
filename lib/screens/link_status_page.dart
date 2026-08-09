import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_footer.dart';

enum LinkStatusReason { expired, limitReached, disabled, notFound }

extension on LinkStatusReason {
  String get title => switch (this) {
    LinkStatusReason.expired => 'This link has expired',
    LinkStatusReason.limitReached => 'Click limit reached',
    LinkStatusReason.disabled => 'This link is unavailable',
    LinkStatusReason.notFound => 'Link not found',
  };

  String get description => switch (this) {
    LinkStatusReason.expired => 'This Shortly link is no longer available.',
    LinkStatusReason.limitReached =>
      'This link has reached its maximum number of visits.',
    LinkStatusReason.disabled => 'This Shortly link is no longer active.',
    LinkStatusReason.notFound =>
      "The Shortly link you opened doesn't exist or is no longer available.",
  };

  IconData get icon => switch (this) {
    LinkStatusReason.expired => Icons.schedule,
    LinkStatusReason.limitReached => Icons.ads_click,
    LinkStatusReason.disabled => Icons.link_off,
    LinkStatusReason.notFound => Icons.search_off,
  };
}

class LinkStatusPage extends StatelessWidget {
  const LinkStatusPage({super.key, required this.reason});

  final LinkStatusReason reason;

  factory LinkStatusPage.fromQueryReason(String? reason) => LinkStatusPage(
    reason: switch (reason) {
      'expired' => LinkStatusReason.expired,
      'limit-reached' => LinkStatusReason.limitReached,
      'disabled' => LinkStatusReason.disabled,
      _ => LinkStatusReason.notFound,
    },
  );

  void _goHome(BuildContext context) {
    Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shortly')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 36,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: AppColors.surfaceTint,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(reason.icon, size: 36),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              reason.title,
                              key: const Key('link-status-title'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              reason.description,
                              key: const Key('link-status-description'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 28),
                            FilledButton(
                              key: const Key('link-status-home-button'),
                              onPressed: () => _goHome(context),
                              child: const Text('Go to Shortly'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const AppFooter(),
          ],
        ),
      ),
    );
  }
}
