import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/short_link.dart';

class LocalHistoryService {
  static const _key = 'safe_link_history_v1';

  Future<List<ShortLink>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final links = <ShortLink>[];
      for (final item in decoded) {
        try {
          links.add(
            ShortLink.fromCacheJson(Map<String, dynamic>.from(item as Map)),
          );
        } catch (_) {
          // Keep other valid entries if one legacy record is malformed.
        }
      }
      return links;
    } catch (_) {
      await preferences.remove(_key);
      return [];
    }
  }

  Future<void> save(List<ShortLink> links) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _key,
      jsonEncode(links.map((link) => link.toJson()).toList()),
    );
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_key);
  }
}
