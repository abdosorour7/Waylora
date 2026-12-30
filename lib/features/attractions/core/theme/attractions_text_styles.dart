import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:waylora/theme/arabic_font.dart';
import 'attractions_colors.dart';

class AttractionsTextStyles {
  AttractionsTextStyles._();

  static TextStyle get headlineLg => GoogleFonts.poppins(
        fontSize: 24,
        height: 32 / 24,
        letterSpacing: -0.25,
        fontWeight: FontWeight.w600,
        color: AttractionsColors.onSurface,
      ).withArabic;

  static TextStyle get headlineMd => GoogleFonts.poppins(
        fontSize: 20,
        height: 28 / 20,
        fontWeight: FontWeight.w600,
        color: AttractionsColors.onSurface,
      ).withArabic;

  static TextStyle get titleMd => GoogleFonts.poppins(
        fontSize: 16,
        height: 22 / 16,
        fontWeight: FontWeight.w600,
        color: AttractionsColors.onSurface,
      ).withArabic;

  static TextStyle get titleSm => GoogleFonts.poppins(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w600,
        color: AttractionsColors.onSurface,
      ).withArabic;

  static TextStyle get bodyMd => GoogleFonts.inter(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
        color: AttractionsColors.onSurface,
      ).withArabic;

  static TextStyle get bodySm => GoogleFonts.inter(
        fontSize: 12,
        height: 16 / 12,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w400,
        color: AttractionsColors.onSurfaceVariant,
      ).withArabic;

  static TextStyle get labelLg => GoogleFonts.inter(
        fontSize: 14,
        height: 20 / 14,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w600,
        color: AttractionsColors.onSurface,
      ).withArabic;

  static TextStyle get labelMd => GoogleFonts.inter(
        fontSize: 12,
        height: 16 / 12,
        letterSpacing: 0.2,
        fontWeight: FontWeight.w600,
        color: AttractionsColors.onSurface,
      ).withArabic;

  static TextStyle get labelSm => GoogleFonts.inter(
        fontSize: 11,
        height: 14 / 11,
        letterSpacing: 0.3,
        fontWeight: FontWeight.w600,
        color: AttractionsColors.onSurface,
      ).withArabic;
}
