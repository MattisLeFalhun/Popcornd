import 'package:flutter/material.dart';

/// Central place for the app's visual theme.
///
/// Popcornd defaults to a dark theme (TVTime-style: dark background, a single
/// warm accent color) since that's the primary look for this kind of media
/// tracking app. Add a light theme here later if it's ever needed.
abstract final class AppTheme {
  static const Color _accent = Color(0xFFFF6B4A); // warm popcorn/orange accent
  static const Color _background = Color(0xFF0F0F12);
  static const Color _surface = Color(0xFF1B1B20);

  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _accent,
        brightness: Brightness.dark,
        surface: _surface,
      ),
      scaffoldBackgroundColor: _background,
    );

    return base.copyWith(
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: _background,
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _surface,
        indicatorColor: _accent.withOpacity(0.25),
      ),
      cardTheme: base.cardTheme.copyWith(
        color: _surface,
        clipBehavior: Clip.antiAlias,
      ),
    );
  }
}
