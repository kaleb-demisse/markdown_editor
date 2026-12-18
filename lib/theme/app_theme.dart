import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';

/// Monochrome design tokens ensuring dark mode strictly uses neutral black and
/// gray shades (R == G == B) with zero blue-black tinting.
class MonochromeTokens {
  final Color canvas;
  final Color surface;
  final Color elevatedSurface;
  final Color border;
  final Color strongBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color codeBackground;
  final Color danger;

  const MonochromeTokens({
    required this.canvas,
    required this.surface,
    required this.elevatedSurface,
    required this.border,
    required this.strongBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.codeBackground,
    required this.danger,
  });

  static const light = MonochromeTokens(
    canvas: Color(0xFFF7F7F7),
    surface: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFEFEFEF),
    border: Color(0xFFE4E4E4),
    strongBorder: Color(0xFFCCCCCC),
    textPrimary: Color(0xFF111111),
    textSecondary: Color(0xFF4A4A4A),
    textMuted: Color(0xFF737373),
    accent: Color(0xFF111111),
    onAccent: Color(0xFFFFFFFF),
    codeBackground: Color(0xFFF2F2F2),
    danger: Color(0xFFB91C1C),
  );

  static const dark = MonochromeTokens(
    canvas: Color(0xFF080808),
    surface: Color(0xFF121212),
    elevatedSurface: Color(0xFF1B1B1B),
    border: Color(0xFF262626),
    strongBorder: Color(0xFF3A3A3A),
    textPrimary: Color(0xFFF5F5F5),
    textSecondary: Color(0xFFBDBDBD),
    textMuted: Color(0xFF8A8A8A),
    accent: Color(0xFFFFFFFF),
    onAccent: Color(0xFF080808),
    codeBackground: Color(0xFF1A1A1A),
    danger: Color(0xFFEF4444),
  );

  static MonochromeTokens of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

class NoteSwatch {
  final int index;
  final String label;
  final Color lightBackground;
  final Color darkBackground;

  const NoteSwatch({
    required this.index,
    required this.label,
    required this.lightBackground,
    required this.darkBackground,
  });

  Color backgroundFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkBackground : lightBackground;
}

class NoteSurfaceStyle {
  final Color background;
  final Color elevated;
  final Color border;
  final Color textPrimary;
  final Color textMuted;
  final Color codeBackground;

  const NoteSurfaceStyle({
    required this.background,
    required this.elevated,
    required this.border,
    required this.textPrimary,
    required this.textMuted,
    required this.codeBackground,
  });
}

/// Curated note background palette defaulting to Pure White in Light Mode and
/// neutral Charcoal Black in Dark Mode, while remaining backward-compatible
/// with legacy Firestore color indices 0..6.
class NotePalette {
  static const List<NoteSwatch> swatches = [
    NoteSwatch(
      index: Note.defaultColorIndex,
      label: 'Default',
      lightBackground: Color(0xFFFFFFFF),
      darkBackground: Color(0xFF121212),
    ),
    NoteSwatch(
      index: 6,
      label: 'Stone',
      lightBackground: Color(0xFFF0F0F0),
      darkBackground: Color(0xFF1E1E1E),
    ),
    NoteSwatch(
      index: 5,
      label: 'Ash',
      lightBackground: Color(0xFFE6E6E6),
      darkBackground: Color(0xFF262626),
    ),
    NoteSwatch(
      index: 2,
      label: 'Warm Sand',
      lightBackground: Color(0xFFFAF5EC),
      darkBackground: Color(0xFF1D1A15),
    ),
    NoteSwatch(
      index: 3,
      label: 'Cream',
      lightBackground: Color(0xFFFAF8EC),
      darkBackground: Color(0xFF1C1B14),
    ),
    NoteSwatch(
      index: 4,
      label: 'Soft Sage',
      lightBackground: Color(0xFFF0F6F1),
      darkBackground: Color(0xFF151C16),
    ),
    NoteSwatch(
      index: 0,
      label: 'Warm Rose',
      lightBackground: Color(0xFFFDF2F2),
      darkBackground: Color(0xFF1D1616),
    ),
    NoteSwatch(
      index: 1,
      label: 'Blush',
      lightBackground: Color(0xFFFAF0F5),
      darkBackground: Color(0xFF1B1518),
    ),
  ];

  static NoteSwatch swatchFor(int? index) {
    if (index == null || index < 0) return swatches.first;
    for (final swatch in swatches) {
      if (swatch.index == index) return swatch;
    }
    return swatches.first;
  }

  static NoteSurfaceStyle resolve(int? index, Brightness brightness) {
    final swatch = swatchFor(index);
    final bg = swatch.backgroundFor(brightness);
    final isDark = brightness == Brightness.dark;
    final tokens = isDark ? MonochromeTokens.dark : MonochromeTokens.light;

    final elevated = Color.alphaBlend(
      (isDark ? Colors.white : Colors.black).withValues(alpha: 0.045),
      bg,
    );
    final border = Color.alphaBlend(
      (isDark ? Colors.white : Colors.black).withValues(alpha: 0.11),
      bg,
    );
    final codeBg = Color.alphaBlend(
      (isDark ? Colors.white : Colors.black).withValues(alpha: 0.055),
      bg,
    );

    return NoteSurfaceStyle(
      background: bg,
      elevated: elevated,
      border: border,
      textPrimary: tokens.textPrimary,
      textMuted: tokens.textMuted,
      codeBackground: codeBg,
    );
  }
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light, MonochromeTokens.light);

  static ThemeData dark() => _build(Brightness.dark, MonochromeTokens.dark);

  static ThemeData _build(Brightness brightness, MonochromeTokens tokens) {
    final isDark = brightness == Brightness.dark;
    final baseScheme = isDark
        ? ColorScheme.dark(
            primary: tokens.accent,
            onPrimary: tokens.onAccent,
            secondary: tokens.textSecondary,
            onSecondary: tokens.onAccent,
            surface: tokens.surface,
            onSurface: tokens.textPrimary,
            onSurfaceVariant: tokens.textMuted,
            surfaceContainerLowest: tokens.canvas,
            surfaceContainerLow: tokens.surface,
            surfaceContainer: tokens.elevatedSurface,
            surfaceContainerHigh: tokens.elevatedSurface,
            surfaceContainerHighest: tokens.elevatedSurface,
            outline: tokens.border,
            outlineVariant: tokens.border,
            error: tokens.danger,
            onError: Colors.white,
            surfaceTint: Colors.transparent,
          )
        : ColorScheme.light(
            primary: tokens.accent,
            onPrimary: tokens.onAccent,
            secondary: tokens.textSecondary,
            onSecondary: tokens.onAccent,
            surface: tokens.surface,
            onSurface: tokens.textPrimary,
            onSurfaceVariant: tokens.textMuted,
            surfaceContainerLowest: tokens.surface,
            surfaceContainerLow: tokens.canvas,
            surfaceContainer: tokens.elevatedSurface,
            surfaceContainerHigh: tokens.elevatedSurface,
            surfaceContainerHighest: tokens.elevatedSurface,
            outline: tokens.border,
            outlineVariant: tokens.border,
            error: tokens.danger,
            onError: Colors.white,
            surfaceTint: Colors.transparent,
          );

    final baseTextTheme = GoogleFonts.interTextTheme(
      isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    ).apply(
      bodyColor: tokens.textPrimary,
      displayColor: tokens.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: tokens.canvas,
      canvasColor: tokens.canvas,
      cardColor: tokens.surface,
      dividerColor: tokens.border,
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.canvas,
        foregroundColor: tokens.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: tokens.textPrimary),
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
          letterSpacing: -0.2,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tokens.accent,
          foregroundColor: tokens.onAccent,
          elevation: 0,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          side: BorderSide(color: tokens.border),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.accent,
        foregroundColor: tokens.onAccent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surface,
        hintStyle: TextStyle(color: tokens.textMuted),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: tokens.accent, width: 1.4),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: tokens.border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: tokens.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF222222) : const Color(0xFF181818),
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static TextStyle monoStyle({
    required Color color,
    double fontSize = 14,
    double height = 1.55,
  }) {
    return GoogleFonts.jetBrainsMono(
      color: color,
      fontSize: fontSize,
      height: height,
    );
  }
}
