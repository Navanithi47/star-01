import 'package:material_ui/material_ui.dart';

/// Centralized Material 3 theme configuration for ClutterX.
abstract final class AppTheme {
  static const Color brandColor = Color(0xFF4F46E5);

  static ThemeData get light => _buildTheme(Brightness.light);

  static ThemeData get dark => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: brandColor,
      brightness: brightness,
    );

    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
    );
  }
}
