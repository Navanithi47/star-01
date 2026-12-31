import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'services/clutter_database_service.dart';
import 'services/preferences_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final SharedPreferences preferences = await SharedPreferences.getInstance();
  ClutterDatabaseService? database;
  try {
    database = await ClutterDatabaseService.open();
  } catch (_) {
    // Web or unsupported platforms fall back to SharedPreferences.
    database = null;
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        clutterDatabaseProvider.overrideWithValue(database),
      ],
      child: const ClutterXApp(),
    ),
  );
}
