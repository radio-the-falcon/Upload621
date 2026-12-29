import 'package:flutter/material.dart';

/// Application theme inspired by e621's deep navy palette with warm amber accents.
class AppTheme {
  const AppTheme._();

  static const Color _primaryNavy = Color(0xFF012E57);
  static const Color _surfaceDark = Color(0xFF0B192C);
  static const Color _cardDark = Color(0xFF152A45);
  static const Color _accentAmber = Color(0xFFFBBF24);

  static const String _fontFamily = 'InstrumentSans';

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _primaryNavy,
      brightness: Brightness.dark,
      primary: _accentAmber,
      onPrimary: const Color(0xFF1A1400),
      secondary: const Color(0xFF38BDF8),
      surface: _surfaceDark,
      surfaceContainerHighest: _cardDark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: _fontFamily,
      scaffoldBackgroundColor: _surfaceDark,
      appBarTheme: const AppBarTheme(
        backgroundColor: _primaryNavy,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0F223A),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _accentAmber, width: 1.6),
        ),
      ),
    );
  }
}
