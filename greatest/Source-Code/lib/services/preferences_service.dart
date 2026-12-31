import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../core/seed_data.dart';
import '../models/clutter_item.dart';
import 'clutter_repository.dart';

/// Provides the initialized [SharedPreferences] instance to the app.
///
/// Overridden in `main.dart` and in widget tests.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden with an initialized instance.',
  );
});

final preferencesServiceProvider = Provider<PreferencesService>((ref) {
  return PreferencesService(ref.watch(sharedPreferencesProvider));
});

/// Active [ClutterRepository] used by item state providers.
final clutterRepositoryProvider = Provider<ClutterRepository>((ref) {
  return ref.watch(preferencesServiceProvider);
});

/// Local-first persistence for clutter items and theme preference.
class PreferencesService implements ClutterRepository {
  PreferencesService(this._preferences);

  final SharedPreferences _preferences;

  @override
  List<ClutterItem> loadItems() {
    final String? raw = _preferences.getString(AppConstants.itemsStorageKey);

    if (raw == null || raw.trim().isEmpty) {
      return List<ClutterItem>.from(ClutterSeedData.items);
    }

    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map(
            (dynamic item) =>
                ClutterItem.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: true);
    } catch (_) {
      // A corrupted local cache should not prevent the app from opening.
      return List<ClutterItem>.from(ClutterSeedData.items);
    }
  }

  @override
  Future<void> saveItems(List<ClutterItem> items) async {
    final String encoded = jsonEncode(
      items.map((ClutterItem item) => item.toJson()).toList(),
    );
    await _preferences.setString(AppConstants.itemsStorageKey, encoded);
  }

  ThemeMode loadThemeMode() {
    final String? value = _preferences.getString(AppConstants.themeStorageKey);

    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    await _preferences.setString(AppConstants.themeStorageKey, mode.name);
  }

  bool loadOnboardingCompleted() {
    return _preferences.getBool(AppConstants.onboardingStorageKey) ?? false;
  }

  Future<void> saveOnboardingCompleted(bool completed) async {
    await _preferences.setBool(AppConstants.onboardingStorageKey, completed);
  }
}
