import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';

typedef FooterExternalLinkLauncher =
    Future<bool> Function(Uri uri, {String? webOnlyWindowName});

class AppFooter extends StatelessWidget {
  const AppFooter({super.key, this.externalLinkLauncher});

  final FooterExternalLinkLauncher? externalLinkLauncher;

  static final creatorUri = Uri.parse('https://x.com/layanitt');

  void _open(BuildContext context, String route) =>
      Navigator.pushNamed(context, route);

  Future<void> _openCreator() async {
    if (externalLinkLauncher case final launcher?) {
      await launcher(creatorUri, webOnlyWindowName: '_blank');
    } else {
      await launchUrl(creatorUri, webOnlyWindowName: '_blank');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final footerItems = <Widget>[
      Text(
        'Shortly',
        key: const Key('footer-brand'),
        style: textTheme.titleMedium?.copyWith(
          color: AppColors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      TextButton(
        key: const Key('footer-about-button'),
        onPressed: () => _open(context, '/about'),
        style: _footerButtonStyle,
        child: const Text('About'),
      ),
      TextButton(
        key: const Key('footer-help-button'),
        onPressed: () => _open(context, '/support'),
        style: _footerButtonStyle,
        child: const Text('Help & Support'),
      ),
      TextButton(
        key: const Key('footer-privacy-button'),
        onPressed: () => _open(context, '/privacy'),
        style: _footerButtonStyle,
        child: const Text('Privacy'),
      ),
      TextButton(
        key: const Key('footer-terms-button'),
        onPressed: () => _open(context, '/terms'),
        style: _footerButtonStyle,
        child: const Text('Terms'),
      ),
      TextButton(
        key: const Key('footer-report-abuse-button'),
        onPressed: () => _open(context, '/report-abuse'),
        style: _footerButtonStyle,
        child: const Text('Report Abuse'),
      ),
      Wrap(
        key: const Key('footer-credit'),
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Made by Layan · ',
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.white.withValues(alpha: 0.78),
            ),
          ),
          Semantics(
            key: const Key('footer-creator-link'),
            link: true,
            label: '@layanitt, external link',
            child: ExcludeSemantics(
              child: TextButton(
                key: const Key('footer-creator-link-button'),
                onPressed: _openCreator,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.white,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  '@layanitt',
                  style: TextStyle(decoration: TextDecoration.underline),
                ),
              ),
            ),
          ),
        ],
      ),
    ];

    return Container(
      key: const Key('website-footer'),
      width: double.infinity,
      color: AppColors.navy,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 1100;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
            child: isDesktop
                ? Row(
                    key: const Key('footer-desktop-row'),
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: footerItems,
                  )
                : Wrap(
                    key: const Key('footer-mobile-wrap'),
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 10,
                    children: footerItems,
                  ),
          );
        },
      ),
    );
  }

  ButtonStyle get _footerButtonStyle => TextButton.styleFrom(
    foregroundColor: AppColors.white,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    minimumSize: const Size(0, 36),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}
