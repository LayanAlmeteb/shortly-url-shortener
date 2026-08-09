import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'controllers/app_controller.dart';
import 'repositories/link_repository.dart';
import 'services/api_service.dart';
import 'services/local_history_service.dart';
import 'services/turnstile_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const rawSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const rawSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  const turnstileSiteKey = String.fromEnvironment('TURNSTILE_SITE_KEY');

  final url = rawSupabaseUrl.trim();
  final anonKey = rawSupabaseAnonKey.trim();
  final isConfigured =
      url.startsWith('https://') &&
      anonKey.isNotEmpty &&
      !url.contains('your-project');

  ApiService api;
  if (isConfigured) {
    await Supabase.initialize(url: url, publishableKey: anonKey);
    api = SupabaseApiService(Supabase.instance.client);
  } else {
    api = UnconfiguredApiService();
  }

  final repository = LinksRepository(api: api, history: LocalHistoryService());
  final controller = AppController(
    repository,
    turnstile: const CloudflareTurnstileTokenProvider(
      siteKey: turnstileSiteKey,
    ),
  )..loadHistory();
  runApp(UrlShortenerApp(controller: controller, api: api));
}
