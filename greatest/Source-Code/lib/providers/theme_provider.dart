import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/preferences_service.dart';

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  late final PreferencesService _preferences;

  @override
  ThemeMode build() {
    _preferences = ref.watch(preferencesServiceProvider);
    return _preferences.loadThemeMode();
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await _preferences.saveThemeMode(mode);
  }
}
