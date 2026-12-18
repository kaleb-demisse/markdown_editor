import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/theme/app_theme.dart';

void main() {
  test('Note model parses legacy color and computes counts', () {
    final note = Note.fromMap('abc', {
      'userId': 'u1',
      'title': 'Sample',
      'content': '# Hello\n\nThis is **Markdown** text.',
      'date': '2026-12-18',
      'color': -1,
    });

    expect(note.color, Note.defaultColorIndex);
    expect(note.wordCount, 6);
    expect(note.plainTextExcerpt, 'Hello This is Markdown text.');
  });

  test('Dark mode tokens are strictly achromatic grayscale (no blue tint)', () {
    const dark = MonochromeTokens.dark;
    for (final color in [
      dark.canvas,
      dark.surface,
      dark.elevatedSurface,
      dark.border,
      dark.strongBorder,
      dark.textPrimary,
      dark.textSecondary,
      dark.textMuted,
      dark.accent,
      dark.onAccent,
      dark.codeBackground,
    ]) {
      final r = (color.r * 255).round();
      final g = (color.g * 255).round();
      final b = (color.b * 255).round();
      expect(r, g, reason: 'Expected neutral gray without green/red bias');
      expect(g, b, reason: 'Expected neutral gray without blue-black bias');
    }
  });

  test('NotePalette defaults to pure white in light mode and charcoal in dark',
      () {
    final lightDefault = NotePalette.resolve(null, Brightness.light);
    final darkDefault = NotePalette.resolve(null, Brightness.dark);

    expect(lightDefault.background, const Color(0xFFFFFFFF));
    expect(darkDefault.background, const Color(0xFF121212));

    // Out-of-range legacy index safely falls back to default.
    expect(
      NotePalette.resolve(999, Brightness.light).background,
      const Color(0xFFFFFFFF),
    );
  });
}
