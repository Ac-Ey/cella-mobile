import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Centralized UiTM purple and gold tokens for the Campus Safety app.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF4A2075);
  static const Color primaryStart = primary;
  static const Color primaryEnd = Color(0xFF2E1248);
  static const Color gold = Color(0xFFD2881E);
  static const Color secondary = gold;
  static const Color background = Color(0xFFF3EEF5);
  static const Color cardBackground = Color(0xFFFBF8FC);
  static const Color navUnselected = Color(0xFF757575);
  static const Color navBar = Color(0xFF241428);
  static const Color accentRed = Color(0xFFEF4444);
}

class AppRadii {
  AppRadii._();

  static const double card = 16.0;
  static const double navBar = 28.0;
}

/// Titanium slate used for borders, secondary marks, and filled actions.
const Color kTitanium = Color(0xFF4A5568);

/// Charcoal-to-slate gradient for dark headers and solid accent fills.
const LinearGradient kDarkHeaderGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF2D3748), Color(0xFF1A202C)],
);

/// Header fill that follows the active theme: pearl with a platinum edge
/// in light mode, charcoal-to-slate in dark mode.
BoxDecoration headerDecoration(BuildContext context) {
  if (Theme.of(context).brightness == Brightness.dark) {
    return const BoxDecoration(gradient: kDarkHeaderGradient);
  }
  return BoxDecoration(
    color: const Color(0xFFF8F9FA),
    border: Border(
      bottom: BorderSide(color: kTitanium.withValues(alpha: 0.35)),
    ),
  );
}

/// Text and icon color that stays readable on [headerDecoration].
Color headerForeground(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? Colors.white
      : const Color(0xFF1A202C);
}

class AppGradients {
  AppGradients._();

  static const LinearGradient primary = kDarkHeaderGradient;
}

class AppTheme {
  AppTheme._();

  static const AppBarTheme appBar = AppBarTheme(
    backgroundColor: AppColors.primary,
    foregroundColor: Colors.white,
    elevation: 0,
    centerTitle: true,
    iconTheme: IconThemeData(color: kTitanium),
    actionsIconTheme: IconThemeData(color: kTitanium),
    titleTextStyle: TextStyle(
      color: Colors.white,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    ),
  );

  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.primary,
        secondary: AppColors.gold,
        error: AppColors.accentRed,
        surface: AppColors.cardBackground,
        onPrimary: Colors.white,
      ),
      appBarTheme: appBar,
      cardTheme: CardThemeData(
        color: AppColors.cardBackground,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: const BorderSide(color: Color(0xFFE6DCEB)),
        ),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: const Color(0xFF2C1438),
        displayColor: const Color(0xFF2C1438),
      ),
      iconTheme: const IconThemeData(color: AppColors.primary),
      elevatedButtonTheme: ElevatedButtonThemeData(style: featureButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: kTitanium, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
        ),
      ),
    );
  }

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: const Color(0xFF1A1022),
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.primary,
        secondary: AppColors.gold,
        error: AppColors.accentRed,
        surface: const Color(0xFF2A1C33),
        onPrimary: Colors.white,
        onSurface: Colors.white,
      ),
      appBarTheme: appBar,
      cardTheme: CardThemeData(
        color: const Color(0xFF2A1C33),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: const BorderSide(color: kTitanium),
        ),
      ),
      iconTheme: const IconThemeData(color: kTitanium),
      elevatedButtonTheme: ElevatedButtonThemeData(style: featureButtonStyle),
    );
  }

  /// Deep purple fill, white label, and a gold edge for SOS, Report, and Alert.
  static final ButtonStyle featureButtonStyle = ElevatedButton.styleFrom(
    backgroundColor: kTitanium,
    foregroundColor: Colors.white,
    textStyle: const TextStyle(fontWeight: FontWeight.w700),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.card),
      side: const BorderSide(color: kTitanium, width: 1.5),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
  );
}

/// Circular gold-and-purple mark used beside the Campus Safety title.
class UitmSeal extends StatelessWidget {
  const UitmSeal({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: kTitanium,
        border: Border.all(color: kTitanium, width: 2),
      ),
      child: Icon(Icons.shield_rounded, color: Colors.white, size: size * 0.58),
    );
  }
}

/// Soft card fill with a 16dp corner, matching the design system.
BoxDecoration appCardDecoration({double radius = AppRadii.card}) {
  return BoxDecoration(
    color: AppColors.cardBackground,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: const Color(0xFFE6DCEB)),
    boxShadow: [
      BoxShadow(
        color: AppColors.primary.withValues(alpha: 0.06),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

/// Montserrat across the material text scale, with light display styles
/// and regular weights everywhere else.
TextTheme _montserratTextTheme(
  TextTheme base, {
  required Color bodyColor,
  required Color displayColor,
}) {
  TextStyle? light(TextStyle? style) =>
      style?.copyWith(fontWeight: FontWeight.w300);
  TextStyle? regular(TextStyle? style) =>
      style?.copyWith(fontWeight: FontWeight.w400);

  final montserrat = GoogleFonts.montserratTextTheme(base);
  return montserrat
      .copyWith(
        displayLarge: light(montserrat.displayLarge),
        displayMedium: light(montserrat.displayMedium),
        displaySmall: light(montserrat.displaySmall),
        headlineLarge: light(montserrat.headlineLarge),
        headlineMedium: regular(montserrat.headlineMedium),
        headlineSmall: regular(montserrat.headlineSmall),
        titleLarge: regular(montserrat.titleLarge),
        titleMedium: regular(montserrat.titleMedium),
        titleSmall: regular(montserrat.titleSmall),
        bodyLarge: regular(montserrat.bodyLarge),
        bodyMedium: regular(montserrat.bodyMedium),
        bodySmall: regular(montserrat.bodySmall),
        labelLarge: regular(montserrat.labelLarge),
        labelMedium: regular(montserrat.labelMedium),
        labelSmall: regular(montserrat.labelSmall),
      )
      .apply(bodyColor: bodyColor, displayColor: displayColor);
}

ThemeData get lightTheme {
  final base = ThemeData(brightness: Brightness.light);
  return base.copyWith(
    scaffoldBackgroundColor: const Color(0xFFF8F9FA),
    colorScheme: ColorScheme.light(
      primary: Colors.black,
      secondary: Colors.grey.shade800,
      surface: Colors.white,
      onSurface: Colors.black87,
    ),
    textTheme: _montserratTextTheme(
      base.textTheme,
      bodyColor: Colors.black87,
      displayColor: Colors.black87,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: const Color(0xFFF8F9FA),
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.black),
      titleTextStyle: GoogleFonts.montserrat(
        color: Colors.black,
        fontSize: 20,
        fontWeight: FontWeight.w400,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
  );
}

ThemeData get darkTheme {
  final base = ThemeData(brightness: Brightness.dark);
  return base.copyWith(
    scaffoldBackgroundColor: const Color(0xFF121212),
    colorScheme: ColorScheme.dark(
      primary: Colors.white,
      secondary: Colors.grey.shade400,
      surface: const Color(0xFF1E1E1E),
      onSurface: Colors.white70,
    ),
    textTheme: _montserratTextTheme(
      base.textTheme,
      bodyColor: Colors.white70,
      displayColor: Colors.white70,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: const Color(0xFF121212),
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      titleTextStyle: GoogleFonts.montserrat(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.w400,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
  );
}
