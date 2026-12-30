import 'package:flutter/material.dart';

import '../domain/accent_color.dart';

/// Semantic color tokens for macronutrients and subtle surface hierarchy.
abstract final class MacroPalette {
  static const carbs = Color(0xFFD97706);
  static const carbsSoft = Color(0xFFFEF3C7);
  static const protein = Color(0xFF0F766E);
  static const proteinSoft = Color(0xFFCCFBF1);
  static const fat = Color(0xFF4F46E5);
  static const fatSoft = Color(0xFFE0E7FF);
  static const rest = Color(0xFF0284C7);
  static const restSoft = Color(0xFFE0F2FE);
  static const canvas = Color(0xFFF2F4F7);
  static const cardBorder = Color(0xFFE5E9F0);
}

/// Curated accent presets with strong visual character across light surfaces.
final List<AccentColor> presetAccentColors = [
  AccentColor.defaultColor, // #166A58 Forest Teal
  AccentColor.parse('#0B63CE')!, // Ocean Blue
  AccentColor.parse('#E05A47')!, // Sunset Coral
  AccentColor.parse('#4F46E5')!, // Royal Indigo
  AccentColor.parse('#C26D0A')!, // Warm Amber
  AccentColor.parse('#BE185D')!, // Berry Rose
  AccentColor.parse('#2F7D57')!, // Sage Green
  AccentColor.parse('#334155')!, // Slate Graphite
];

double contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  return ((a > b ? a : b) + 0.05) / ((a > b ? b : a) + 0.05);
}

/// Black or white guarantees at least 4.5:1 on every opaque RGB color.
Color textOnAccent(Color accent) =>
    contrastRatio(Colors.black, accent) >= contrastRatio(Colors.white, accent)
    ? Colors.black
    : Colors.white;

/// Keep the selected RGB exact on filled controls; darken colored foregrounds
/// only when they would be hard to read on the light canvas.
Color readableAccent(Color accent, Color background) {
  if (contrastRatio(accent, background) >= 4.5) return accent;
  for (var step = 1; step <= 20; step++) {
    final candidate = Color.lerp(accent, Colors.black, step / 20)!;
    if (contrastRatio(candidate, background) >= 4.5) return candidate;
  }
  return Colors.black;
}

ThemeData buildAppTheme(AccentColor selected) {
  final accent = Color(selected.argb);
  const canvas = MacroPalette.canvas;
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    surface: canvas,
  ).copyWith(primary: accent, onPrimary: textOnAccent(accent));
  final ink = readableAccent(accent, canvas);
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final text = base.textTheme.copyWith(
    headlineLarge: base.textTheme.headlineLarge?.copyWith(
      fontSize: 30,
      fontWeight: FontWeight.w700,
      height: 1.18,
      letterSpacing: -0.4,
    ),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -0.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
    titleLarge: base.textTheme.titleLarge?.copyWith(
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.28,
      letterSpacing: -0.1,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    titleSmall: base.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
    labelLarge: base.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    ),
  );
  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: canvas,
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(
        fontSize: 21,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: MacroPalette.cardBorder, width: 1),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelSmall?.copyWith(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? ink
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: const BorderSide(color: MacroPalette.cardBorder),
      selectedColor: scheme.primaryContainer,
      checkmarkColor: ink,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: ink,
      linearTrackColor: MacroPalette.cardBorder,
      borderRadius: BorderRadius.circular(999),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: canvas,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: MacroPalette.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: ink, width: 2),
      ),
      floatingLabelStyle: TextStyle(color: ink, fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: BorderSide(color: ink.withValues(alpha: 0.35)),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(48, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: ink,
      thumbColor: ink,
      valueIndicatorColor: ink,
      valueIndicatorTextStyle: TextStyle(color: textOnAccent(ink)),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: ink,
      selectionHandleColor: ink,
    ),
    datePickerTheme: DatePickerThemeData(
      dayForegroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? scheme.onPrimary : null,
      ),
      todayForegroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? scheme.onPrimary : ink,
      ),
      todayBorder: BorderSide(color: ink),
    ),
  );
}
