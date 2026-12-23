import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// AppColors - MyPlan Unified Color System
/// Primary Blue (#179FD2) + Secondary Dark Blue (#065A7B)
class AppColors {
  // Primary Colors - Blue Palette (Existing Identity)
  static const Color brandSky = Color(0xFF42BCEB);           // #42BCEB
  static const Color brandBlue = Color(0xFF179FD2);          // #179FD2 (Primary Blue)
  static const Color brandBlueDark = Color(0xFF087FA8);      // #087FA8
  static const Color brandCyan = Color(0xFF64D5F2);          // #64D5F2

  // Secondary Dark Blue (Harmonious Deep Azure: #164E6B)
  static const Color secondaryDarkBlue = Color(0xFF164E6B);  // #164E6B
  static const Color brandBlueDeep = secondaryDarkBlue;

  // Gradient Colors
  static const Color gradientStart = Color(0xFFA8E5F8);      // #A8E5F8
  static const Color gradientMiddle = Color(0xFF63C8EF);     // #63C8EF
  static const Color gradientEnd = Color(0xFFD8F2FC);        // #D8F2FC

  // Background & Surface
  static const Color background = Color(0xFFF3F8FC);         // #F3F8FC
  static const Color surface = Color(0xFFFFFFFF);            // #FFFFFF
  static const Color surfaceSoft = Color(0xFFEAF4FA);        // #EAF4FA
  static const Color surfaceBlueTint = Color(0xFFE1F2FC);    // #E1F2FC
  static const Color cardBg = Color(0xFFFFFFFF);             // Alias untuk surface

  // Text Colors
  static const Color textPrimary = Color(0xFF172B3A);        // #172B3A
  static const Color textSecondary = Color(0xFF667987);      // #667987
  static const Color textMuted = Color(0xFF72899A);          // #72899A

  // Border
  static const Color border = Color(0xFFE3EDF3);             // #E3EDF3
  static const Color borderLight = Color(0xFFEDF4FA);        // #EDF4FA

  // Status Colors
  static const Color success = Color(0xFF16865C);            // #16865C
  static const Color warning = Color(0xFFB96B12);            // #B96B12
  static const Color danger = Color(0xFFC53D4B);             // #C53D4B

  // Gamification Colors
  static const Color streak = Color(0xFFF28C45);             // #F28C45 (Orange/Fire)
  static const Color xp = Color(0xFF258CCB);                 // #258CCB (Blue)
  static const Color level = Color(0xFF3478D4);              // #3478D4 (Blue)
  static const Color achievement = Color(0xFFD49A24);        // #D49A24 (Gold)
  static const Color reward = Color(0xFF8C70D6);             // #8C70D6 (Purple)

  // Aliases for easier use
  static const Color primaryDark = brandBlueDark;
  static const Color primary = brandBlue;
  static const Color primaryLight = brandSky;
  
  // Legacy aliases (old green theme references) - for backward compatibility
  static const Color streakOrange = streak;
  
  // Legacy green theme colors (for existing screens/widgets)
  // These are kept for backward compatibility during transition
  static const Color highFocusBg = Color(0xFFFFECE5);
  static const Color highFocusText = Color(0xFFD9480F);
  static const Color highFocusBorder = Color(0xFFFFD8A8);
  
  static const Color mediumBg = Color(0xFFE7F5FF);
  static const Color mediumText = Color(0xFF1C7ED6);
  static const Color mediumBorder = Color(0xFFD0EBFF);
  
  static const Color chillBg = Color(0xFFEBFBEE);
  static const Color chillText = Color(0xFF2B8A3E);
  static const Color chillBorder = Color(0xFFD3F9D8);
  
  static const Color primarySage = Color(0xFF2D6A4F);
  static const Color accentGreen = Color(0xFF52B788);
  
  static const Color streakBg = Color(0xFFFFF0EB);
  static const Color borderSubtle = Color(0xFFF0F2F5);
  static const Color cardSubtle = Color(0xFFF1F4F6);
}

/// MyPlan App Theme — Outfit Typography + Clean Modern Minimalist System
class AppTheme {
  static ThemeData get lightTheme {
    final baseTextTheme = GoogleFonts.outfitTextTheme();

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: GoogleFonts.outfit().fontFamily,

      // Primary & Secondary Color Scheme
      primaryColor: AppColors.brandBlue,
      colorScheme: const ColorScheme.light(
        primary: AppColors.brandBlue,
        onPrimary: Colors.white,
        primaryContainer: AppColors.surfaceBlueTint,
        onPrimaryContainer: AppColors.secondaryDarkBlue,
        secondary: AppColors.secondaryDarkBlue,
        onSecondary: Colors.white,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        error: AppColors.danger,
        onError: Colors.white,
      ),

      // Typography — Outfit (Display/Heading/Section/Card/Button: w500, Body: w400, Caption: w300/w400, Stats: w500/w600)
      textTheme: baseTextTheme.copyWith(
        displaySmall: GoogleFonts.outfit(
          fontSize: 26,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
          height: 1.25,
          letterSpacing: -0.4,
        ),
        headlineLarge: GoogleFonts.outfit(
          fontSize: 24,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
          height: 1.3,
          letterSpacing: -0.3,
        ),
        headlineMedium: GoogleFonts.outfit(
          fontSize: 19,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
          height: 1.35,
          letterSpacing: -0.2,
        ),
        headlineSmall: GoogleFonts.outfit(
          fontSize: 16.5,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
          height: 1.38,
        ),
        titleLarge: GoogleFonts.outfit(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
        titleMedium: GoogleFonts.outfit(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
        titleSmall: GoogleFonts.outfit(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
        bodyLarge: GoogleFonts.outfit(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: AppColors.textPrimary,
          height: 1.48,
        ),
        bodyMedium: GoogleFonts.outfit(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: AppColors.textSecondary,
          height: 1.45,
        ),
        bodySmall: GoogleFonts.outfit(
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          color: AppColors.textMuted,
          height: 1.38,
        ),
        labelLarge: GoogleFonts.outfit(
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
        labelMedium: GoogleFonts.outfit(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
        labelSmall: GoogleFonts.outfit(
          fontSize: 11.5,
          fontWeight: FontWeight.w400,
          color: AppColors.textMuted,
          letterSpacing: 0.2,
        ),
      ),

      // AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        titleTextStyle: GoogleFonts.outfit(
          fontSize: 19,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
      ),

      // Cards
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(
            color: AppColors.borderLight,
            width: 1,
          ),
        ),
        margin: EdgeInsets.zero,
      ),

      // Dialogs & Bottom Sheets
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),

      // Buttons
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.secondaryDarkBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: GoogleFonts.outfit(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.secondaryDarkBlue,
          side: const BorderSide(color: AppColors.border),
          textStyle: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.brandBlueDark,
          textStyle: GoogleFonts.outfit(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),

      dividerColor: AppColors.borderLight,
    );
  }
}

