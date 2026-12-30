import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Poppins and Inter have no Arabic letters, so Arabic text would drop to the
/// phone's default Naskh font. This makes it use Alexandria instead.
extension ArabicFont on TextStyle {
  TextStyle get withArabic => copyWith(
        fontFamilyFallback: [
          GoogleFonts.alexandria(fontWeight: fontWeight).fontFamily!,
        ],
      );
}
