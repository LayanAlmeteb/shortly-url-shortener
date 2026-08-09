import 'package:flutter/material.dart';

import 'controllers/app_controller.dart';
import 'screens/help_support_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/link_status_page.dart';
import 'screens/trust_pages.dart';
import 'screens/unlock_page.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';
import 'utils/app_route_observer.dart';

class UrlShortenerApp extends StatelessWidget {
  const UrlShortenerApp({
    super.key,
    required this.controller,
    required this.api,
  });

  final AppController controller;
  final ApiService api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shortly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: '/',
      navigatorObservers: [appRouteObserver],
      routes: {
        '/': (_) => HomeScreen(controller: controller),
        '/history': (_) => HistoryScreen(controller: controller),
        '/about': (_) => const AboutShortlyScreen(),
        '/support': (_) => const HelpSupportScreen(),
        '/privacy': (_) => const PrivacyPolicyScreen(),
        '/terms': (_) => const TermsAcceptableUseScreen(),
        '/report-abuse': (_) => const ReportAbuseScreen(),
        '/unlock': (_) => UnlockPage(api: api, code: null),
        '/link-status': (_) => LinkStatusPage.fromQueryReason(null),
      },
      onGenerateRoute: (settings) {
        final uri = Uri.tryParse(settings.name ?? '');
        return switch (uri?.path) {
          '/unlock' => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) =>
                UnlockPage(api: api, code: uri?.queryParameters['code']),
          ),
          '/link-status' => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) =>
                LinkStatusPage.fromQueryReason(uri?.queryParameters['reason']),
          ),
          _ => null,
        };
      },
    );
  }
}
