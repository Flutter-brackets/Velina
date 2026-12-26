import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';

/// Luxury theme and system UI configuration for VELINA.
class AppTheme {
  const AppTheme._();

  /// Locally bundled geometric Arabic/Latin font family registered in pubspec.yaml.
  static const String primaryFontFamily = 'IBMPlexSansArabic';

  /// Dark status & navigation bar icons over Velina's light cream/white theme.
  static const SystemUiOverlayStyle systemUiOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.creamBackground,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.primaryBackground,
      primaryColor: AppColors.luxuryGold,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.luxuryGold,
        secondary: AppColors.luxuryGold,
        surface: AppColors.darkCharcoal,
        onPrimary: AppColors.primaryBackground,
        onSurface: AppColors.pureWhite,
      ),
      fontFamily: primaryFontFamily,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.primaryBackground,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.luxuryGold),
        systemOverlayStyle: systemUiOverlayStyle,
      ),
    );
  }
}
