import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class ProgressRepository {
  static const String _progressKey = 'buntzauber.progress';
  static const String _lastOpenedPageKey = 'buntzauber.last_opened_page';

  SharedPreferences? _preferences;

  Future<void> initialize() async {
    _preferences ??= await SharedPreferences.getInstance();
  }

  Future<Map<String, Map<String, String>>> loadAllProgress() async {
    await initialize();

    final rawJson = _preferences!.getString(_progressKey);
    if (rawJson == null || rawJson.isEmpty) {
      return <String, Map<String, String>>{};
    }

    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    return decoded.map(
      (pageId, rawFills) => MapEntry(
        pageId,
        Map<String, String>.from(rawFills as Map<dynamic, dynamic>),
      ),
    );
  }

  Future<void> savePageProgress(
    String pageId,
    Map<String, String> fills,
  ) async {
    await initialize();

    final allProgress = await loadAllProgress();
    allProgress[pageId] = fills;

    await _preferences!.setString(
      _progressKey,
      jsonEncode(allProgress),
    );
  }

  Future<String?> loadLastOpenedPageId() async {
    await initialize();
    return _preferences!.getString(_lastOpenedPageKey);
  }

  Future<void> saveLastOpenedPageId(String pageId) async {
    await initialize();
    await _preferences!.setString(_lastOpenedPageKey, pageId);
  }
}
