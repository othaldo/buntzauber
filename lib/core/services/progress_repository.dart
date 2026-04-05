import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/coloring_progress_data.dart';

class ProgressRepository {
  static const String _progressKey = 'buntzauber.progress';
  static const String _lastOpenedPageKey = 'buntzauber.last_opened_page';

  SharedPreferences? _preferences;

  Future<void> initialize() async {
    _preferences ??= await SharedPreferences.getInstance();
  }

  Future<Map<String, ColoringProgressData>> loadAllProgress() async {
    await initialize();

    final rawJson = _preferences!.getString(_progressKey);
    if (rawJson == null || rawJson.isEmpty) {
      return <String, ColoringProgressData>{};
    }

    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    return decoded.map(
      (pageId, rawProgress) => MapEntry(
        pageId,
        ColoringProgressData.fromStorage(rawProgress),
      ),
    );
  }

  Future<void> savePageProgress(
    String pageId,
    ColoringProgressData progress,
  ) async {
    await initialize();

    final allProgress = await loadAllProgress();
    allProgress[pageId] = progress;

    await _preferences!.setString(
      _progressKey,
      jsonEncode(
        allProgress.map(
          (key, value) => MapEntry(key, value.toStorage()),
        ),
      ),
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
