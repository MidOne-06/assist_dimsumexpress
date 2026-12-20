import 'package:flutter/material.dart';

/// Tokens visuales de la aplicación. Mantener aquí la identidad para que
/// todas las vistas compartan los mismos colores y estados.
abstract final class AppColors {
  static const lightBackground = Color(0xffdceaf4);
  static const lightSurface = Color(0xfff4f8fc);
  static const lightSurfaceSoft = Color(0xffd5e4f0);
  static const lightText = Color(0xff14283a);
  static const lightSecondary = Color(0xff486273);
  static const background = Color(0xff101b2b);
  static const surface = Color(0xff23394d);
  static const surfaceSoft = Color(0xff172a3c);
  static const primary = Color(0xffed2442);
  static const primaryPressed = Color(0xffc91935);
  static const primarySoft = Color(0xff294861);
  static const textPrimary = Color(0xffeaf2fa);
  // Contrast-safe neutral blue: readable on both atmospheric themes.
  static const textSecondary = Color(0xff9fb6c9);
  static const textMuted = Color(0xff7892a8);
  static const outline = Color(0xff35566c);
  static const success = Color(0xff2bd576);
  static const warning = Color(0xffffb454);
  static const error = Color(0xffff6b7d);
  static const accentBlue = Color(0xff83afde);
}

ThemeData buildAppTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Plus Jakarta Sans',
  brightness: Brightness.dark,
  scaffoldBackgroundColor: AppColors.background,
  colorScheme: const ColorScheme.dark(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    outline: AppColors.outline,
    error: AppColors.error,
  ),
  textTheme: const TextTheme(
    headlineMedium: TextStyle(
      color: AppColors.textPrimary,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      height: 1.1,
    ),
    displaySmall: TextStyle(
      color: AppColors.textPrimary,
      fontSize: 34,
      fontWeight: FontWeight.w800,
      height: 1.05,
    ),
    titleLarge: TextStyle(
      color: AppColors.textPrimary,
      fontSize: 20,
      fontWeight: FontWeight.w700,
    ),
    bodyLarge: TextStyle(
      color: AppColors.textPrimary,
      fontSize: 16,
      height: 1.35,
    ),
    bodyMedium: TextStyle(
      color: AppColors.textSecondary,
      fontSize: 14,
      height: 1.35,
    ),
    labelMedium: TextStyle(
      color: AppColors.textSecondary,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: AppColors.surface,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.outline),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.outline),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.primary, width: 1.5),
    ),
  ),
);

ThemeData buildLightAppTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Plus Jakarta Sans',
  brightness: Brightness.light,
  scaffoldBackgroundColor: AppColors.lightBackground,
  colorScheme: const ColorScheme.light(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    surface: AppColors.lightSurface,
    onSurface: AppColors.lightText,
    outline: Color(0xffb8c9d8),
    error: Color(0xffb3261e),
  ),
  textTheme: const TextTheme(
    displaySmall: TextStyle(
      color: AppColors.lightText,
      fontSize: 34,
      fontWeight: FontWeight.w600,
      height: 1.05,
    ),
    headlineMedium: TextStyle(
      color: AppColors.lightText,
      fontSize: 28,
      fontWeight: FontWeight.w600,
    ),
    titleLarge: TextStyle(
      color: AppColors.lightText,
      fontSize: 20,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: TextStyle(
      color: AppColors.lightText,
      fontSize: 16,
      height: 1.35,
    ),
    bodyMedium: TextStyle(
      color: AppColors.lightSecondary,
      fontSize: 14,
      height: 1.35,
    ),
  ),
);
