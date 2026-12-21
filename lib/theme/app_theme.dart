import 'package:flutter/material.dart';

/// Green-and-white palette for Where Am I?
class AppColors {
  AppColors._();

  static const Color forestGreen = Color(0xFF0D4F2B);
  static const Color emeraldGreen = Color(0xFF157F47);
  static const Color leafGreen = Color(0xFF1E9E58);
  static const Color brightMint = Color(0xFF34C77B);
  static const Color mintTint = Color(0xFFDDF4E6);
  static const Color softMint = Color(0xFFF8FBF9);
  static const Color white = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF0D2818);
  static const Color textMuted = Color(0xFF4A6B57);
  static const Color borderGreen = Color(0xFFDCECE2);
  static const Color dangerRed = Color(0xFFC62828);
  static const Color proGold = Color(0xFFD97706);
  static const Color proGoldSoft = Color(0xFFFEF3C7);
}

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.emeraldGreen,
      primary: AppColors.emeraldGreen,
      onPrimary: AppColors.white,
      secondary: AppColors.leafGreen,
      onSecondary: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.textDark,
      primaryContainer: AppColors.mintTint,
      onPrimaryContainer: AppColors.forestGreen,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.softMint,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.forestGreen,
        foregroundColor: AppColors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderGreen, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.white,
        selectedColor: AppColors.emeraldGreen,
        labelStyle: const TextStyle(color: AppColors.textDark),
        secondaryLabelStyle: const TextStyle(color: AppColors.white),
        side: const BorderSide(color: AppColors.borderGreen),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.emeraldGreen,
        foregroundColor: AppColors.white,
      ),
    );
  }
}
