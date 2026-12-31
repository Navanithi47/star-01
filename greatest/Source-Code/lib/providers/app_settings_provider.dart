import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../services/clutter_database_service.dart';
import '../services/preferences_service.dart';

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettings>(AppSettingsNotifier.new);

/// Persists [AppSettings] in SQLite (`user_preferences`) with SharedPreferences
/// fallback for web/tests.
class AppSettingsNotifier extends Notifier<AppSettings> {
  static const String _prefKey = 'clutterx.app_settings.v1';

  late final SharedPreferences _preferences;
  ClutterDatabaseService? _database;
  bool _hasUserModified = false;

  @override
  AppSettings build() {
    _preferences = ref.watch(sharedPreferencesProvider);
    _database = ref.watch(clutterDatabaseProvider);
    _hasUserModified = false;
    if (_database != null) {
      Future<void>.microtask(_loadFromDatabase);
    }

    final String? raw = _preferences.getString(_prefKey);
    if (raw == null || raw.trim().isEmpty) return const AppSettings();
    try {
      return AppSettings.decode(raw);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> _loadFromDatabase() async {
    final ClutterDatabaseService? db = _database;
    if (db == null) return;
    final String? raw = await db.getPreference(_prefKey);
    if (!ref.mounted || _hasUserModified || raw == null || raw.trim().isEmpty) {
      return;
    }
    try {
      state = AppSettings.decode(raw);
    } catch (_) {
      // Ignore malformed JSON.
    }
  }

  Future<void> updateSettings(AppSettings Function(AppSettings current) fn) async {
    _hasUserModified = true;
    final AppSettings next = fn(state);
    state = next;
    final String encoded = next.encode();
    await _database?.setPreference(_prefKey, encoded);
    await _preferences.setString(_prefKey, encoded);
  }

  Future<void> addExcludedFolder(String folder) async {
    final String trimmed = folder.trim();
    if (trimmed.isEmpty) return;
    if (state.excludedFolders.any(
      (String f) => f.toLowerCase() == trimmed.toLowerCase(),
    )) {
      return;
    }
    await updateSettings(
      (AppSettings s) =>
          s.copyWith(excludedFolders: <String>[...s.excludedFolders, trimmed]),
    );
  }

  Future<void> removeExcludedFolder(String folder) async {
    await updateSettings(
      (AppSettings s) => s.copyWith(
        excludedFolders: s.excludedFolders
            .where((String f) => f != folder)
            .toList(growable: false),
      ),
    );
  }
}
