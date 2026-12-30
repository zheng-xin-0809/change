import 'package:flutter/material.dart';

import '../domain/accent_color.dart';

/// Legacy semantic color tokens retained for backwards compatibility.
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

/// Theme-aware surface, border, macro, and status palette for light & dark mode.
class AppSurfacePalette extends ThemeExtension<AppSurfacePalette> {
  const AppSurfacePalette({
    required this.canvas,
    required this.card,
    required this.cardSubtle,
    required this.border,
    required this.shadow,
    required this.carbs,
    required this.carbsSoft,
    required this.carbsOnSoft,
    required this.protein,
    required this.proteinSoft,
    required this.proteinOnSoft,
    required this.fat,
    required this.fatSoft,
    required this.fatOnSoft,
    required this.rest,
    required this.restSoft,
    required this.restOnSoft,
    required this.otherMeal,
    required this.accentSoft,
  });

  final Color canvas;
  final Color card;
  final Color cardSubtle;
  final Color border;
  final Color shadow;
  final Color carbs;
  final Color carbsSoft;
  final Color carbsOnSoft;
  final Color protein;
  final Color proteinSoft;
  final Color proteinOnSoft;
  final Color fat;
  final Color fatSoft;
  final Color fatOnSoft;
  final Color rest;
  final Color restSoft;
  final Color restOnSoft;
  final Color otherMeal;
  final Color accentSoft;

  static const AppSurfacePalette light = AppSurfacePalette(
    canvas: Color(0xFFF4F6F9),
    card: Color(0xFFFFFFFF),
    cardSubtle: Color(0xFFF6F8FB),
    border: Color(0xFFE4E8EF),
    shadow: Color(0x0A0F172A),
    carbs: Color(0xFFD97706),
    carbsSoft: Color(0xFFFEF3C7),
    carbsOnSoft: Color(0xFF92400E),
    protein: Color(0xFF0F766E),
    proteinSoft: Color(0xFFE6F4F1),
    proteinOnSoft: Color(0xFF115E59),
    fat: Color(0xFF4F46E5),
    fatSoft: Color(0xFFE8ECFF),
    fatOnSoft: Color(0xFF3730A3),
    rest: Color(0xFF0284C7),
    restSoft: Color(0xFFE0F2FE),
    restOnSoft: Color(0xFF075985),
    otherMeal: Color(0xFF475569),
    accentSoft: Color(0xFFE3F0ED),
  );

  static const AppSurfacePalette dark = AppSurfacePalette(
    canvas: Color(0xFF0B0F14),
    card: Color(0xFF151B23),
    cardSubtle: Color(0xFF1C2430),
    border: Color(0xFF253040),
    shadow: Color(0x00000000),
    carbs: Color(0xFFF59E0B),
    carbsSoft: Color(0x2EF59E0B),
    carbsOnSoft: Color(0xFFFCD34D),
    protein: Color(0xFF14B8A6),
    proteinSoft: Color(0x2E14B8A6),
    proteinOnSoft: Color(0xFF5EEAD4),
    fat: Color(0xFF818CF8),
    fatSoft: Color(0x2E818CF8),
    fatOnSoft: Color(0xFFC7D2FE),
    rest: Color(0xFF38BDF8),
    restSoft: Color(0x2E38BDF8),
    restOnSoft: Color(0xFF7DD3FC),
    otherMeal: Color(0xFF94A3B8),
    accentSoft: Color(0xFF1D3536),
  );

  /// Safely resolves the active [AppSurfacePalette], falling back cleanly if
  /// the theme extension has not been registered.
  static AppSurfacePalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppSurfacePalette>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppSurfacePalette copyWith({
    Color? canvas,
    Color? card,
    Color? cardSubtle,
    Color? border,
    Color? shadow,
    Color? carbs,
    Color? carbsSoft,
    Color? carbsOnSoft,
    Color? protein,
    Color? proteinSoft,
    Color? proteinOnSoft,
    Color? fat,
    Color? fatSoft,
    Color? fatOnSoft,
    Color? rest,
    Color? restSoft,
    Color? restOnSoft,
    Color? otherMeal,
    Color? accentSoft,
  }) => AppSurfacePalette(
    canvas: canvas ?? this.canvas,
    card: card ?? this.card,
    cardSubtle: cardSubtle ?? this.cardSubtle,
    border: border ?? this.border,
    shadow: shadow ?? this.shadow,
    carbs: carbs ?? this.carbs,
    carbsSoft: carbsSoft ?? this.carbsSoft,
    carbsOnSoft: carbsOnSoft ?? this.carbsOnSoft,
    protein: protein ?? this.protein,
    proteinSoft: proteinSoft ?? this.proteinSoft,
    proteinOnSoft: proteinOnSoft ?? this.proteinOnSoft,
    fat: fat ?? this.fat,
    fatSoft: fatSoft ?? this.fatSoft,
    fatOnSoft: fatOnSoft ?? this.fatOnSoft,
    rest: rest ?? this.rest,
    restSoft: restSoft ?? this.restSoft,
    restOnSoft: restOnSoft ?? this.restOnSoft,
    otherMeal: otherMeal ?? this.otherMeal,
    accentSoft: accentSoft ?? this.accentSoft,
  );

  @override
  AppSurfacePalette lerp(ThemeExtension<AppSurfacePalette>? other, double t) {
    if (other is! AppSurfacePalette) return this;
    return AppSurfacePalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardSubtle: Color.lerp(cardSubtle, other.cardSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      carbs: Color.lerp(carbs, other.carbs, t)!,
      carbsSoft: Color.lerp(carbsSoft, other.carbsSoft, t)!,
      carbsOnSoft: Color.lerp(carbsOnSoft, other.carbsOnSoft, t)!,
      protein: Color.lerp(protein, other.protein, t)!,
      proteinSoft: Color.lerp(proteinSoft, other.proteinSoft, t)!,
      proteinOnSoft: Color.lerp(proteinOnSoft, other.proteinOnSoft, t)!,
      fat: Color.lerp(fat, other.fat, t)!,
      fatSoft: Color.lerp(fatSoft, other.fatSoft, t)!,
      fatOnSoft: Color.lerp(fatOnSoft, other.fatOnSoft, t)!,
      rest: Color.lerp(rest, other.rest, t)!,
      restSoft: Color.lerp(restSoft, other.restSoft, t)!,
      restOnSoft: Color.lerp(restOnSoft, other.restOnSoft, t)!,
      otherMeal: Color.lerp(otherMeal, other.otherMeal, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
    );
  }
}

/// Curated accent presets with strong visual character across light & dark surfaces.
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

/// Keep the selected RGB exact on filled controls; lighten on dark backgrounds
/// or darken on light backgrounds until colored foregrounds reach >= 4.5:1.
Color readableAccent(Color accent, Color background) {
  if (contrastRatio(accent, background) >= 4.5) return accent;
  final target = background.computeLuminance() < 0.5
      ? Colors.white
      : Colors.black;
  for (var step = 1; step <= 20; step++) {
    final candidate = Color.lerp(accent, target, step / 20)!;
    if (contrastRatio(candidate, background) >= 4.5) return candidate;
  }
  return target;
}

ThemeData buildAppTheme(
  AccentColor selected, {
  Brightness brightness = Brightness.light,
}) {
  final isDark = brightness == Brightness.dark;
  final accent = Color(selected.argb);
  final basePalette = isDark ? AppSurfacePalette.dark : AppSurfacePalette.light;
  final canvas = basePalette.canvas;
  final card = basePalette.card;
  final ink = readableAccent(accent, isDark ? card : canvas);
  final accentSoft = Color.alphaBlend(
    ink.withValues(alpha: isDark ? 0.22 : 0.12),
    card,
  );
  final onAccentSoft = readableAccent(accent, accentSoft);
  final surfacePalette = basePalette.copyWith(accentSoft: accentSoft);

  final scheme =
      ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
        surface: canvas,
      ).copyWith(
        primary: accent,
        onPrimary: textOnAccent(accent),
        primaryContainer: accentSoft,
        onPrimaryContainer: onAccentSoft,
        secondaryContainer: accentSoft,
        onSecondaryContainer: onAccentSoft,
        surfaceContainerLowest: card,
        surfaceContainerLow: surfacePalette.cardSubtle,
        outlineVariant: surfacePalette.border,
      );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
  );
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

  final snackBarBg = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF182230);
  final snackBarFg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  final snackBarAction = readableAccent(accent, snackBarBg);

  return base.copyWith(
    extensions: [surfacePalette],
    textTheme: text,
    scaffoldBackgroundColor: canvas,
    dividerTheme: DividerThemeData(
      color: surfacePalette.border,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(
        fontSize: 21,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: surfacePalette.border, width: 1),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: isDark
            ? BorderSide(color: surfacePalette.border, width: 1)
            : BorderSide.none,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: snackBarBg,
      contentTextStyle: text.bodyMedium?.copyWith(
        color: snackBarFg,
        fontWeight: FontWeight.w500,
      ),
      actionTextColor: snackBarAction,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      dismissDirection: DismissDirection.horizontal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isDark ? const Color(0x1F0F172A) : const Color(0x1FFFFFFF),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: surfacePalette.border)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : surfacePalette.cardSubtle,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.onSurface,
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        textStyle: WidgetStatePropertyAll(
          text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: accentSoft,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? onAccentSoft
              : scheme.onSurfaceVariant,
        ),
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
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide(color: surfacePalette.border),
      selectedColor: accentSoft,
      checkmarkColor: ink,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: ink,
      linearTrackColor: surfacePalette.border,
      borderRadius: BorderRadius.circular(999),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfacePalette.cardSubtle,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: surfacePalette.border),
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
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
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
