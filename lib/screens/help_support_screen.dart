import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../support/support_constants.dart';
import '../theme/app_theme.dart';
import '../widgets/app_footer.dart';

typedef EmailLauncher = Future<bool> Function(Uri uri);
typedef EmailCopier = Future<void> Function(String email);

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key, this.emailLauncher, this.emailCopier});

  final EmailLauncher? emailLauncher;
  final EmailCopier? emailCopier;

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  bool _emailLaunchFailed = false;

  Future<bool> _launchEmail(Uri uri) {
    if (widget.emailLauncher case final launcher?) return launcher(uri);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openEmail() async {
    var opened = false;
    try {
      opened = await _launchEmail(SupportConstants.emailUri);
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    setState(() => _emailLaunchFailed = !opened);
  }

  Future<void> _copyEmail() async {
    if (widget.emailCopier case final copier?) {
      await copier(SupportConstants.email);
    } else {
      await Clipboard.setData(
        const ClipboardData(text: SupportConstants.email),
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Support email copied.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(title: const Text('Help & Support')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final horizontalPadding = constraints.maxWidth >= 900
                      ? 40.0
                      : 20.0;
                  return DecoratedBox(
                    decoration: const BoxDecoration(color: AppColors.navy),
                    child: SingleChildScrollView(
                      key: const Key('help-support-scroll-view'),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ColoredBox(
                              color: AppColors.white,
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  horizontalPadding,
                                  28,
                                  horizontalPadding,
                                  36,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 1180,
                                    ),
                                    child: _SupportContent(
                                      emailLaunchFailed: _emailLaunchFailed,
                                      onContact: _openEmail,
                                      onReport: _openEmail,
                                      onCopy: _copyEmail,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const AppFooter(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportContent extends StatelessWidget {
  const _SupportContent({
    required this.emailLaunchFailed,
    required this.onContact,
    required this.onReport,
    required this.onCopy,
  });

  final bool emailLaunchFailed;
  final VoidCallback onContact;
  final VoidCallback onReport;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'How can we help?',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Find quick answers below, or send our support team the details we need to help.',
        ),
        const SizedBox(height: 28),
        MediaQuery.sizeOf(context).width < 840
            ? const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TroubleshootingCard(),
                  SizedBox(height: 16),
                  _FaqCard(),
                ],
              )
            : const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _TroubleshootingCard()),
                  SizedBox(width: 16),
                  Expanded(child: _FaqCard()),
                ],
              ),
        const SizedBox(height: 16),
        _ContactCard(
          emailLaunchFailed: emailLaunchFailed,
          onContact: onContact,
          onReport: onReport,
          onCopy: onCopy,
        ),
        const SizedBox(height: 16),
        const _PrivacyCard(),
      ],
    );
  }
}

class _TroubleshootingCard extends StatelessWidget {
  const _TroubleshootingCard();

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      icon: Icons.build_circle_outlined,
      title: 'Quick troubleshooting',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          _TroubleshootingItem(
            number: '1',
            text: 'Check that the long URL starts with http:// or https://.',
          ),
          _TroubleshootingItem(
            number: '2',
            text: 'Confirm your internet connection, then try again.',
          ),
          _TroubleshootingItem(
            number: '3',
            text:
                'Refresh the page or reopen the app if a link looks outdated.',
          ),
          _TroubleshootingItem(
            number: '4',
            text:
                'Check expiration and click-limit settings for inactive links.',
          ),
        ],
      ),
    );
  }
}

class _TroubleshootingItem extends StatelessWidget {
  const _TroubleshootingItem({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: AppColors.surfaceTint,
            child: Text(
              number,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _FaqCard extends StatelessWidget {
  const _FaqCard();

  @override
  Widget build(BuildContext context) {
    return const _SectionCard(
      icon: Icons.quiz_outlined,
      title: 'Frequently asked questions',
      child: Column(
        children: [
          _FaqItem(
            question: 'Why is my short link not opening?',
            answer:
                'The link may be disabled, expired, or past its click limit. Check its status in History.',
          ),
          _FaqItem(
            question: 'Where is my link history stored?',
            answer:
                'History is saved on this device. Clearing browser or app data may remove it.',
          ),
          _FaqItem(
            question: 'Can I change a destination after shortening?',
            answer:
                'A link destination cannot currently be edited. Create a new short link instead.',
          ),
        ],
      ),
    );
  }
}

class _FaqItem extends StatelessWidget {
  const _FaqItem({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 12),
      title: Text(
        question,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      children: [Align(alignment: Alignment.centerLeft, child: Text(answer))],
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.emailLaunchFailed,
    required this.onContact,
    required this.onReport,
    required this.onCopy,
  });

  final bool emailLaunchFailed;
  final VoidCallback onContact;
  final VoidCallback onReport;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      icon: Icons.support_agent,
      title: 'Contact support',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Your email will include a short template so you can share useful troubleshooting details.',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                key: const Key('contact-support-button'),
                onPressed: onContact,
                icon: const Icon(Icons.email_outlined),
                label: const Text('Contact Support'),
              ),
              OutlinedButton.icon(
                key: const Key('report-problem-button'),
                onPressed: onReport,
                icon: const Icon(Icons.bug_report_outlined),
                label: const Text('Report a Problem'),
              ),
            ],
          ),
          if (emailLaunchFailed) ...[
            const SizedBox(height: 16),
            Container(
              key: const Key('email-launch-failure'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "We couldn't open your email app. Copy the address below and email us when you're ready.",
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          const SelectableText(
            SupportConstants.email,
            key: Key('selectable-support-email'),
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('copy-support-email-button'),
              onPressed: onCopy,
              icon: const Icon(Icons.copy),
              label: const Text('Copy email address'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard();

  @override
  Widget build(BuildContext context) {
    return const _SectionCard(
      key: Key('privacy-notice'),
      icon: Icons.privacy_tip_outlined,
      title: 'Privacy',
      footer: Text('App version ${SupportConstants.appVersion}'),
      child: Text(
        'Only include information needed to investigate your request. Do not send passwords or other sensitive personal information. Support details are used only to respond and troubleshoot.',
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.footer,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
            if (footer case final footer?) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.bodySmall,
                child: footer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
