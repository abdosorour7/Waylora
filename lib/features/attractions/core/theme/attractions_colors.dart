import 'package:flutter/material.dart';
import 'package:waylora/theme/app_theme.dart';

class AttractionsColors {
  AttractionsColors._();

  // Brand
  static const Color primary = AppColors.primary;
  static const Color onPrimary = AppColors.onPrimary;
  static const Color primaryContainer = AppColors.primaryContainer;
  static const Color onPrimaryContainer = AppColors.onPrimaryContainer;

  // Accent
  static const Color accent = AppColors.accent;
  static const Color onAccent = AppColors.onAccent;
  static const Color accentContainer = AppColors.accentContainer;
  static const Color onAccentContainer = AppColors.onAccentContainer;

  // Surfaces
  static const Color background = AppColors.background;
  static const Color surface = AppColors.surface;
  static const Color surfaceContainerLowest = AppColors.surfaceWhite;
  static const Color surfaceContainerLow = AppColors.surfaceLow;
  static const Color surfaceContainer = AppColors.surfaceMedium;
  static const Color surfaceContainerHigh = AppColors.surfaceHigh;

  // Text & Borders
  static const Color onSurface = AppColors.textPrimary;
  static const Color onSurfaceVariant = AppColors.textSecondary;
  static const Color outline = AppColors.outline;
  static const Color outlineVariant = AppColors.outlineVariant;

  // Semantic
  static const Color success = AppColors.success;
  static const Color successContainer = AppColors.successContainer;
  static const Color onSuccessContainer = Color(0xFF14532D);

  static const Color warning = AppColors.warning;
  static const Color warningContainer = AppColors.warningContainer;
  static const Color onWarningContainer = AppColors.onAccentContainer;

  static const Color error = AppColors.error;
  static const Color errorContainer = AppColors.errorContainer;
  static const Color onErrorContainer = Color(0xFF93000A);
}