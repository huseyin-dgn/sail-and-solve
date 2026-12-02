// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

abstract final class AppColors {
  static const ocean = Color(0xFF36B8E4);
  static const sea = Color(0xFF8DDEF3);
  static const sun = Color(0xFFFFD31A);
  static const coral = Color(0xFFFF805D);
  static const green = Color(0xFF65CB84);
  static const cream = Color(0xFFFFEDC8);
  static const ink = Color(0xFF08345D);
  static const paper = Color(0xFFFFF8E9);
  static const muted = Color(0xFF365670);
  static const error = Color(0xFFAC3426);
  static const deepOcean = Color(0xFF1787B0);
  static const quayEdge = Color(0xFFCBAE7B);
  static const quayShade = Color(0xFFE2C894);
  static const sunShade = Color(0xFFD58A00);
}

abstract final class AppTheme {
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.ocean,
      primary: AppColors.ink,
      onPrimary: AppColors.paper,
      secondary: AppColors.sun,
      onSecondary: AppColors.ink,
      surface: AppColors.paper,
      onSurface: AppColors.ink,
      error: AppColors.error,
    ),
    scaffoldBackgroundColor: AppColors.cream,
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: AppColors.sun,
      thumbColor: AppColors.sunShade,
      inactiveTrackColor: Color(0xFFD9C9AD),
      trackHeight: 5,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.disabled) ? Colors.grey : AppColors.paper),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? AppColors.sun
              : const Color(0xFFB8ADA0)),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 38,
        fontWeight: FontWeight.w900,
        color: AppColors.ink,
        height: 1.12,
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
      bodyLarge: TextStyle(fontSize: 16, color: AppColors.ink, height: 1.5),
      bodyMedium: TextStyle(fontSize: 14, color: AppColors.muted, height: 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.sun,
        foregroundColor: AppColors.ink,
        minimumSize: const Size(48, 58),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.paper,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        minimumSize: const Size(48, 54),
        side: BorderSide(
          color: AppColors.ink.withValues(alpha: .12),
          width: 1.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.paper,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.paper,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: AppColors.ink.withValues(alpha: .16)),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.all(18),
    ),
  );
}
