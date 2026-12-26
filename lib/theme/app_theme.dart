import 'package:flutter/material.dart';

/// Emerald Atlas green-and-white palette for Where Am I?
class AppColors {
  AppColors._();

  static const Color forestGreen = Color(0xFF1B4332);
  static const Color emeraldGreen = Color(0xFF2D6A4F);
  static const Color leafGreen = Color(0xFF40916C);
  static const Color brightMint = Color(0xFF52B788);
  static const Color mintTint = Color(0xFFE8F5E9);
  static const Color softMint = Color(0xFFF4F8F5);
  static const Color white = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF112419);
  static const Color textMuted = Color(0xFF4A6B57);
  static const Color borderGreen = Color(0xFFD8E7DD);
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
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderGreen, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.white,
        selectedColor: AppColors.forestGreen,
        labelStyle: const TextStyle(
          color: AppColors.textDark,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: const TextStyle(
          color: AppColors.white,
          fontWeight: FontWeight.w600,
        ),
        side: const BorderSide(color: AppColors.borderGreen),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.emeraldGreen,
          foregroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.forestGreen,
          side: const BorderSide(color: AppColors.borderGreen, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.emeraldGreen,
        foregroundColor: AppColors.white,
      ),
    );
  }
}
