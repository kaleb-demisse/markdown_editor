import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/theme/app_theme.dart';

/// Builds a crisp editorial [MarkdownStyleSheet] tuned to the note's active
/// light or dark surface.
MarkdownStyleSheet buildEditorialMarkdownStyle(
  BuildContext context,
  NoteSurfaceStyle surface,
) {
  final baseTheme = Theme.of(context).textTheme;
  final bodyStyle = (baseTheme.bodyMedium ?? const TextStyle()).copyWith(
    fontSize: 14.5,
    height: 1.6,
    color: surface.textPrimary,
  );

  return MarkdownStyleSheet(
    p: bodyStyle,
    h1: bodyStyle.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -0.4,
    ),
    h2: bodyStyle.copyWith(
      fontSize: 18.5,
      fontWeight: FontWeight.w700,
      height: 1.3,
      letterSpacing: -0.25,
    ),
    h3: bodyStyle.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    h4: bodyStyle.copyWith(
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
    ),
    h1Padding: const EdgeInsets.only(top: 12, bottom: 6),
    h2Padding: const EdgeInsets.only(top: 10, bottom: 5),
    h3Padding: const EdgeInsets.only(top: 8, bottom: 4),
    pPadding: const EdgeInsets.only(bottom: 8),
    strong: bodyStyle.copyWith(fontWeight: FontWeight.w700),
    em: bodyStyle.copyWith(fontStyle: FontStyle.italic),
    del: bodyStyle.copyWith(
      decoration: TextDecoration.lineThrough,
      color: surface.textMuted,
    ),
    a: bodyStyle.copyWith(
      decoration: TextDecoration.underline,
      decorationColor: surface.textMuted,
      fontWeight: FontWeight.w500,
    ),
    blockquote: bodyStyle.copyWith(
      color: surface.textMuted,
      fontStyle: FontStyle.italic,
    ),
    blockquotePadding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
    blockquoteDecoration: BoxDecoration(
      border: Border(
        left: BorderSide(color: surface.textMuted, width: 2),
      ),
    ),
    code: AppTheme.monoStyle(
      color: surface.textPrimary,
      fontSize: 12.5,
      height: 1.45,
    ).copyWith(backgroundColor: surface.codeBackground),
    codeblockPadding: const EdgeInsets.all(12),
    codeblockDecoration: BoxDecoration(
      color: surface.codeBackground,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: surface.border),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: surface.border, width: 1),
      ),
    ),
    listBullet: bodyStyle.copyWith(color: surface.textMuted),
    tableHead: bodyStyle.copyWith(fontWeight: FontWeight.w600, fontSize: 13.5),
    tableBody: bodyStyle.copyWith(fontSize: 13.5),
    tableBorder: TableBorder.all(color: surface.border, width: 1),
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    checkbox: TextStyle(color: surface.textPrimary),
  );
}
