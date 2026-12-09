import 'package:flutter/material.dart';

/// Marketplace typeface. The Figma file uses Segoe UI, which cannot be
/// bundled; Selawik (Microsoft, SIL OFL 1.1, assets/fonts/selawik) is its
/// metric-compatible stand-in, so lines wrap where the design wraps them.
/// Glyphs Selawik lacks (₹, ✓, ★) fall back to the platform font.
const String kMkFontFamily = 'Selawik';

/// Drop-in replacement for the `GoogleFonts.notoSans(...)` calls the
/// marketplace used before, with the same parameters.
TextStyle mkFont({
  TextStyle? textStyle,
  Color? color,
  double? fontSize,
  FontWeight? fontWeight,
  FontStyle? fontStyle,
  double? letterSpacing,
  double? height,
  TextDecoration? decoration,
  Color? decorationColor,
  TextDecorationStyle? decorationStyle,
  double? decorationThickness,
  List<Shadow>? shadows,
}) =>
    (textStyle ?? const TextStyle()).copyWith(
      fontFamily: kMkFontFamily,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
      decorationColor: decorationColor,
      decorationStyle: decorationStyle,
      decorationThickness: decorationThickness,
      shadows: shadows,
    );
