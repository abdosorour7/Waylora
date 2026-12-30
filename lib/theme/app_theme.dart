
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Waylora shared design system.
/// All team members should use these values instead of hardcoded styles.

abstract class AppColors {
  // Brand
  static const primary = Color(0xFF147D73);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFE5EEE9);
  static const onPrimaryContainer = Color(0xFF104E48);

  // Secondary
  static const secondary = Color(0xFFE5EEE9);
  static const onSecondary = Color(0xFF292929);

  // Accent
  static const accent = Color(0xFFF59E0B);
  static const onAccent = Color(0xFF292929);
  static const accentContainer = Color(0xFFFEF3C7);
  static const onAccentContainer = Color(0xFF78350F);

  // Background & surfaces
  static const background = Color(0xFFF7F6F1);
  static const surface = Color(0xFFF7F6F1);
  static const surfaceWhite = Color(0xFFFFFFFF);
  static const surfaceLow = Color(0xFFE5EEE9);
  static const surfaceMedium = Color(0xFFE9EAE4);
  static const surfaceHigh = Color(0xFFE1E4DE);

  // Text
  static const textPrimary = Color(0xFF292929);
  static const textSecondary = Color(0xFF666666);

  // Borders
  static const outline = Color(0xFFB8C5BF);
  static const outlineVariant = Color(0xFFE0E5E1);

  // Semantic colors
  static const success = Color(0xFF15803D);
  static const successContainer = Color(0xFFDCFCE7);

  static const warning = Color(0xFFB45309);
  static const warningContainer = Color(0xFFFEF3C7);

  static const error = Color(0xFFBA1A1A);
  static const errorContainer = Color(0xFFFFDAD6);

  static const scrim = Color(0xFF0F172A);
}

/// Shared spacing values.
abstract class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const section = 24.0;

  static const inputSpacing = 16.0;
  static const pageMargin = 24.0;
}

/// Shared border radius values.
abstract class AppRadius {
  static const sm = 8.0;
  static const normal = 12.0;
  static const md = 16.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const full = 9999.0;
}

/// Shared typography.
abstract class AppTextStyles {
  // Display
  static final displayLarge = GoogleFonts.poppins(
    fontSize: 36,
    fontWeight: FontWeight.w700,
    height: 44 / 36,
    letterSpacing: -0.5,
    color: AppColors.textPrimary,
  );

  static final displayLargeMobile = GoogleFonts.poppins(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 34 / 28,
    letterSpacing: -0.25,
    color: AppColors.textPrimary,
  );

  // Headlines
  static final headlineLarge = GoogleFonts.poppins(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    height: 32 / 24,
    letterSpacing: -0.25,
    color: AppColors.textPrimary,
  );

  static final headlineMedium = GoogleFonts.poppins(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 28 / 20,
    color: AppColors.textPrimary,
  );

  // Titles
  static final titleLarge = GoogleFonts.poppins(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 24 / 18,
    color: AppColors.textPrimary,
  );

  static final titleMedium = GoogleFonts.poppins(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 22 / 16,
    color: AppColors.textPrimary,
  );

  static final titleSmall = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
    color: AppColors.textPrimary,
  );

  // Body
  static final bodyLarge = GoogleFonts.inter(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
    color: AppColors.textPrimary,
  );

  static final bodyMedium = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20 / 14,
    color: AppColors.textPrimary,
  );

  static final bodySmall = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16 / 12,
    letterSpacing: 0.1,
    color: AppColors.textSecondary,
  );

  // Labels
  static final labelLarge = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
    letterSpacing: 0.1,
  );

  static final labelMedium = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 16 / 12,
    letterSpacing: 0.2,
  );

  static final labelSmall = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 14 / 11,
    letterSpacing: 0.3,
  );

  // Code
  static final code = GoogleFonts.sourceCodePro();

  // Compatibility aliases
  static final headline = headlineLarge;
  static final body = bodyMedium;
}

abstract class AppTheme {
  static final ColorScheme _colorScheme = ColorScheme.light(
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.onPrimaryContainer,

    secondary: AppColors.secondary,
    onSecondary: AppColors.onSecondary,
    secondaryContainer: AppColors.secondary,
    onSecondaryContainer: AppColors.textPrimary,

    surface: AppColors.surfaceWhite,
    onSurface: AppColors.textPrimary,
    onSurfaceVariant: AppColors.textSecondary,

    outline: AppColors.outline,
    outlineVariant: AppColors.outlineVariant,

    error: AppColors.error,
    onError: Colors.white,
    errorContainer: AppColors.errorContainer,
    onErrorContainer: Color(0xFF93000A),
  );

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: _colorScheme,
    scaffoldBackgroundColor: AppColors.background,

    // Typography
    textTheme: const TextTheme().copyWith(
      displayLarge: AppTextStyles.displayLarge,
      displayMedium: AppTextStyles.displayLargeMobile,
      headlineLarge: AppTextStyles.headlineLarge,
      headlineMedium: AppTextStyles.headlineMedium,
      titleLarge: AppTextStyles.titleLarge,
      titleMedium: AppTextStyles.titleMedium,
      titleSmall: AppTextStyles.titleSmall,
      bodyLarge: AppTextStyles.bodyLarge,
      bodyMedium: AppTextStyles.bodyMedium,
      bodySmall: AppTextStyles.bodySmall,
      labelLarge: AppTextStyles.labelLarge,
      labelMedium: AppTextStyles.labelMedium,
      labelSmall: AppTextStyles.labelSmall,
    ),

    // App Bar
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
    ),

    // Input Fields
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceWhite,

      constraints: const BoxConstraints(
        minHeight: 58,
      ),

      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.lg,
      ),

      hintStyle: AppTextStyles.bodyMedium.copyWith(
        color: AppColors.textSecondary,
      ),

      labelStyle: AppTextStyles.bodyMedium.copyWith(
        color: AppColors.textSecondary,
      ),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(
          color: AppColors.outlineVariant,
        ),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(
          color: AppColors.outlineVariant,
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(
          color: AppColors.primary,
          width: 1.5,
        ),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(
          color: AppColors.error,
        ),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(
          color: AppColors.error,
          width: 1.5,
        ),
      ),
    ),

    // Primary Buttons
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        minimumSize: const Size(double.infinity, 52),
        elevation: 0,
        disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.5),
        disabledForegroundColor: AppColors.onPrimary,
        textStyle: AppTextStyles.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),

    // Filled buttons share the corner shape of the outlined ones beside them.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),

    // Outlined Buttons
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        minimumSize: const Size(double.infinity, 52),
        side: const BorderSide(
          color: AppColors.primary,
        ),
        textStyle: AppTextStyles.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),

    // Text Buttons
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: AppTextStyles.labelLarge,
      ),
    ),

    // Cards
    cardTheme: CardThemeData(
      color: AppColors.surfaceWhite,
      elevation: 1,
      shadowColor: AppColors.scrim.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(
          color: AppColors.outlineVariant,
        ),
      ),
      margin: EdgeInsets.zero,
    ),

    // Chips
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceLow,
      selectedColor: AppColors.primaryContainer,
      labelStyle: AppTextStyles.labelMedium,
      side: const BorderSide(
        color: AppColors.outlineVariant,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
    ),

    // Bottom Navigation
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.surfaceWhite,
      selectedItemColor: AppColors.primary,
      unselectedItemColor: AppColors.textSecondary,
      type: BottomNavigationBarType.fixed,
      elevation: 2,
    ),

    // Dividers
    dividerTheme: const DividerThemeData(
      color: AppColors.outlineVariant,
      thickness: 1,
      space: 1,
    ),

    // Snack Bars
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.textPrimary,
      contentTextStyle: AppTextStyles.bodyMedium.copyWith(
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    ),
  );

  static ThemeData forLocale(Locale locale) {
    if (locale.languageCode != 'ar') return lightTheme;
    final t = lightTheme.textTheme;
    TextStyle? arabic(TextStyle? s) => GoogleFonts.alexandria(textStyle: s);
    return lightTheme.copyWith(
      textTheme: t.copyWith(
        displayLarge: arabic(t.displayLarge),
        displayMedium: arabic(t.displayMedium),
        headlineLarge: arabic(t.headlineLarge),
        headlineMedium: arabic(t.headlineMedium),
        titleLarge: arabic(t.titleLarge),
        titleMedium: arabic(t.titleMedium),
        titleSmall: arabic(t.titleSmall),
        bodyLarge: arabic(t.bodyLarge),
        bodyMedium: arabic(t.bodyMedium),
        bodySmall: arabic(t.bodySmall),
        labelLarge: arabic(t.labelLarge),
        labelMedium: arabic(t.labelMedium),
        labelSmall: arabic(t.labelSmall),
      ),
    );
  }
}
