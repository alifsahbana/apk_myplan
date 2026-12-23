import 'package:flutter/material.dart';

/// Design tokens untuk MyPlan sesuai DESIGN.md
/// 
/// Sistem warna blue gradient blur + glassmorphism
class AppColors {
  // Primary Brand Color (#2087D5)
  static const Color brandBlue = Color(0xFF2087D5);          // #2087D5 (Primary Blue)
  static const Color brandSky = Color(0xFF2087D5);           // Alias to #2087D5
  static const Color brandBlueDark = Color(0xFF2087D5);      // Alias to #2087D5
  static const Color brandCyan = Color(0xFF2087D5);          // Alias to #2087D5
  static const Color secondaryDarkBlue = Color(0xFF2087D5);  // Alias to #2087D5 (no navy)
  static const Color brandBlueDeep = Color(0xFF2087D5);      // Alias to #2087D5

  // Gradient Colors (kept for backward compatibility, mapped to flat primary/tint)
  static const Color gradientStart = Color(0xFFE6F2FC);
  static const Color gradientMiddle = Color(0xFF2087D5);
  static const Color gradientEnd = Color(0xFFF7FAFC);

  // Background & Surface
  static const Color background = Color(0xFFF7FAFC);         // #F7FAFC
  static const Color surface = Color(0xFFFFFFFF);            // #FFFFFF
  static const Color surfaceSoft = Color(0xFFF0F6FB);        // Soft tint of #2087D5
  static const Color surfaceBlueTint = Color(0xFFE6F2FC);    // Light tint of #2087D5

  // Text Colors
  static const Color textPrimary = Color(0xFF263238);        // #263238
  static const Color textSecondary = Color(0xFF718096);      // #718096
  static const Color textMuted = Color(0xFF718096);          // #718096

  // Border
  static const Color border = Color(0xFFE8EEF3);             // #E8EEF3
  static const Color borderLight = Color(0xFFE8EEF3);        // #E8EEF3

  // Status Colors
  static const Color success = Color(0xFF16865C);            // #16865C
  static const Color warning = Color(0xFFB96B12);            // #B96B12
  static const Color danger = Color(0xFFC53D4B);             // #C53D4B

  // Gamification Colors
  static const Color streak = Color(0xFFF28C45);             // #F28C45 (Orange)
  static const Color xp = Color(0xFF2087D5);                 // #2087D5 (Primary Blue)
  static const Color level = Color(0xFF2087D5);              // #2087D5 (Primary Blue)
  static const Color achievement = Color(0xFFD49A24);        // #D49A24 (Gold)
  static const Color reward = Color(0xFF8C70D6);             // #8C70D6 (Purple)

  // Aliases for easier use
  static const Color primaryDark = brandBlue;
  static const Color primary = brandBlue;
  static const Color primaryLight = surfaceBlueTint;
}

/// Typography tokens dengan font Outfit
class AppTypography {
  // Display / Heading: Outfit Medium (500)
  static const TextStyle headlineLarge = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w500,
    height: 32 / 24,
    letterSpacing: -0.3,
  );

  // Section Title: Outfit Medium (500)
  static const TextStyle headlineMedium = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w500,
    height: 26 / 19,
    letterSpacing: -0.2,
  );

  // Card Title: Outfit Medium (500)
  static const TextStyle headlineSmall = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 22 / 16,
  );

  // Body Large: Outfit Regular (400)
  static const TextStyle bodyLarge = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 22 / 15,
  );

  // Body Medium: Outfit Regular (400)
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20 / 14,
  );

  // Body Small / Secondary: Outfit Regular (400)
  static const TextStyle bodySmall = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 18 / 13,
  );

  // Button Text: Outfit Medium (500)
  static const TextStyle labelLarge = TextStyle(
    fontSize: 14.5,
    fontWeight: FontWeight.w500,
    height: 20 / 14.5,
  );

  // Label Medium: Outfit Medium (500)
  static const TextStyle labelMedium = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 18 / 13,
  );

  // Label Small: Outfit Medium (500)
  static const TextStyle labelSmall = TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    height: 16 / 11.5,
    letterSpacing: 0.15,
  );

  // Caption: Outfit Light (300) / Regular (400)
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16 / 12,
  );
}

/// Spacing tokens
class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double gutter = 16;
  static const double gutterSm = 12;
}

/// Border radius tokens
class AppRadius {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double full = 9999;
}

/// Shadow definitions
class AppShadows {
  static const BoxShadow sm = BoxShadow(
    color: Color.fromARGB(13, 0, 0, 0),
    blurRadius: 2,
    offset: Offset(0, 1),
  );

  static const BoxShadow md = BoxShadow(
    color: Color.fromARGB(20, 0, 0, 0),
    blurRadius: 8,
    offset: Offset(0, 2),
  );

  static const BoxShadow lg = BoxShadow(
    color: Color.fromARGB(25, 0, 0, 0),
    blurRadius: 12,
    offset: Offset(0, 4),
  );

  // Blue-tinted shadow for primary elements
  static const BoxShadow blueSm = BoxShadow(
    color: Color.fromARGB(20, 23, 159, 210),
    blurRadius: 4,
    offset: Offset(0, 2),
  );
}
