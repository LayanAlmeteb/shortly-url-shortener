import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../support/support_constants.dart';
import '../theme/app_theme.dart';
import '../widgets/app_footer.dart';

typedef AbuseEmailLauncher = Future<bool> Function(Uri uri);

class AboutShortlyScreen extends StatelessWidget {
  const AboutShortlyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _TrustPageScaffold(
      title: 'About Shortly',
      introduction:
          'Shortly is a URL-shortening service for creating short, shareable links.',
      children: [
        _TrustSection(
          title: 'Link options',
          paragraphs: [
            'Links can include optional expiration, click limits, and password protection.',
          ],
        ),
        _TrustSection(
          title: 'Responsible use',
          paragraphs: [
            'Shortly includes safeguards intended to reduce abuse. Malicious or abusive use is prohibited under the existing Terms & Acceptable Use.',
            'Potential abuse can be reported through the Report Abuse page.',
          ],
        ),
        _TrustSection(
          title: 'Support',
          paragraphs: [
            'For questions or assistance, use the existing Shortly support contact:',
          ],
          child: SelectableText(
            SupportConstants.email,
            key: Key('about-support-email'),
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        _SupportRouteButton(
          key: Key('about-contact-support-button'),
          label: 'Contact support',
        ),
      ],
    );
  }
}

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _TrustPageScaffold(
      title: 'Privacy Policy',
      introduction:
          'Shortly is a URL-shortening service. This policy explains the limited information the service processes to create, manage, and protect short links.',
      children: [
        const _TrustSection(
          title: 'Information used to provide Shortly',
          paragraphs: [
            'When you shorten a URL, Shortly must process and store the destination URL so the short link can redirect visitors to it.',
            'Link settings may also be stored when you use them, including expiration dates, click limits, and whether a link is password protected.',
            'For password-protected links, Shortly stores a securely hashed verifier used to check the password. The raw password is not stored.',
          ],
        ),
        const _TrustSection(
          title: 'Operating and protecting the service',
          paragraphs: [
            'Limited technical and security information may be processed as necessary to operate Shortly, maintain secure sessions, prevent abuse, verify security challenges, and enforce rate limits.',
            'Shortly does not sell user data. The project does not include advertising trackers or an analytics service.',
          ],
        ),
        const _TrustSection(
          title: 'Support and privacy questions',
          paragraphs: [
            'Support and abuse messages are sent through your email provider. Include only the information needed to investigate your request, and do not send passwords, authentication codes, payment information, or other sensitive credentials.',
            'For privacy questions, use the existing Shortly support contact:',
          ],
          child: SelectableText(
            SupportConstants.email,
            key: Key('privacy-support-email'),
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        _SupportRouteButton(
          key: const Key('privacy-contact-support-button'),
          label: 'Contact support about privacy',
        ),
      ],
    );
  }
}

class TermsAcceptableUseScreen extends StatelessWidget {
  const TermsAcceptableUseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _TrustPageScaffold(
      title: 'Terms & Acceptable Use',
      introduction:
          'By using Shortly, you agree to use the service responsibly and only for destinations you are permitted to share.',
      children: [
        _TrustSection(
          title: 'Acceptable Use',
          paragraphs: [
            'You must not use Shortly for phishing, malware distribution, credential theft, scams or fraud, spam campaigns, impersonation intended to deceive, illegal content or activity, attempts to bypass security systems, abusive redirect chains, or to conceal malicious destinations.',
            'Shortly may disable links that violate these rules.',
          ],
        ),
        _TrustSection(
          title: 'Your responsibility',
          paragraphs: [
            'You are responsible for the destination URLs you shorten and for ensuring that your use of those destinations is lawful and appropriate.',
            'Shortly does not endorse a third-party destination merely because it can be reached through a Shortly link.',
          ],
        ),
        _TrustSection(
          title: 'Availability',
          paragraphs: [
            'The availability of Shortly or any individual short link is not guaranteed indefinitely. Links may become unavailable because of expiration, click limits, disabling, service changes, or enforcement of these rules.',
          ],
        ),
      ],
    );
  }
}

class ReportAbuseScreen extends StatefulWidget {
  const ReportAbuseScreen({super.key, this.emailLauncher});

  final AbuseEmailLauncher? emailLauncher;

  @override
  State<ReportAbuseScreen> createState() => _ReportAbuseScreenState();
}

class _ReportAbuseScreenState extends State<ReportAbuseScreen> {
  bool _emailLaunchFailed = false;

  static final _abuseEmailUri = Uri(
    scheme: 'mailto',
    path: SupportConstants.email,
    queryParameters: const {
      'subject': 'Shortly Abuse Report',
      'body': '''Hello,

Shortly URL being reported:

Why I believe this link is harmful:

Optional relevant context:
''',
    },
  );

  Future<void> _openAbuseReport() async {
    var opened = false;
    try {
      if (widget.emailLauncher case final launcher?) {
        opened = await launcher(_abuseEmailUri);
      } else {
        opened = await launchUrl(
          _abuseEmailUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    setState(() => _emailLaunchFailed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    return _TrustPageScaffold(
      title: 'Report Abuse',
      introduction:
          'If a Shortly link appears suspicious, harmful, or abusive, report it through the existing support email so it can be reviewed.',
      children: [
        const _TrustSection(
          title: 'What to include',
          paragraphs: [
            'Please include the Shortly URL being reported, a short explanation of why you believe it is harmful, and any relevant context that may help with review. Additional context is optional.',
          ],
        ),
        const _SensitiveInformationWarning(),
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('send-abuse-report-button'),
          onPressed: _openAbuseReport,
          icon: const Icon(Icons.email_outlined),
          label: const Text('Email an abuse report'),
        ),
        const SizedBox(height: 12),
        const SelectableText(
          SupportConstants.email,
          key: Key('abuse-support-email'),
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        if (_emailLaunchFailed) ...[
          const SizedBox(height: 16),
          Container(
            key: const Key('abuse-email-launch-failure'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceTint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: const Text(
              "We couldn't open your email app. Copy the support address above and send your report when you're ready.",
            ),
          ),
        ],
      ],
    );
  }
}

class _TrustPageScaffold extends StatelessWidget {
  const _TrustPageScaffold({
    required this.title,
    required this.introduction,
    required this.children,
  });

  final String title;
  final String introduction;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: SingleChildScrollView(
          key: Key('${title.toLowerCase().replaceAll(' ', '-')}-scroll-view'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: AppColors.white,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 40),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              key: Key(
                                '${title.toLowerCase().replaceAll(' ', '-')}-title',
                              ),
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            introduction,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 28),
                          ..._withSpacing(children),
                          const SizedBox(height: 28),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              key: const Key('trust-page-home-button'),
                              onPressed: () =>
                                  Navigator.pushNamed(context, '/'),
                              icon: const Icon(Icons.arrow_back),
                              label: const Text('Return to Shortly'),
                            ),
                          ),
                        ],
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
  }

  static List<Widget> _withSpacing(List<Widget> children) => [
    for (var index = 0; index < children.length; index++) ...[
      children[index],
      if (index != children.length - 1) const SizedBox(height: 20),
    ],
  ];
}

class _TrustSection extends StatelessWidget {
  const _TrustSection({
    required this.title,
    required this.paragraphs,
    this.child,
  });

  final String title;
  final List<String> paragraphs;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < paragraphs.length; index++) ...[
              Text(paragraphs[index]),
              if (index != paragraphs.length - 1) const SizedBox(height: 12),
            ],
            if (child case final child?) ...[const SizedBox(height: 12), child],
          ],
        ),
      ),
    );
  }
}

class _SensitiveInformationWarning extends StatelessWidget {
  const _SensitiveInformationWarning();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('abuse-sensitive-information-warning'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Never send passwords, authentication codes, payment information, or other sensitive credentials in an abuse report.',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportRouteButton extends StatelessWidget {
  const _SupportRouteButton({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FilledButton.icon(
        onPressed: () => Navigator.pushNamed(context, '/support'),
        icon: const Icon(Icons.support_agent),
        label: Text(label),
      ),
    );
  }
}
