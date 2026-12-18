import 'dart:math' as math;

import 'package:flutter/services.dart';

/// Pure text-editing transforms for the Markdown formatting toolbar and shortcuts.
class MarkdownFormatter {
  static const List<String> headingPrefixes = ['# ', '## ', '### '];

  /// Wraps or unwraps [value.selection] with [prefix] and [suffix].
  static TextEditingValue wrapSelection(
    TextEditingValue value, {
    required String prefix,
    required String suffix,
    String placeholder = 'text',
  }) {
    final text = value.text;
    final sel = _normalizedSelection(value);
    final start = sel.start;
    final end = sel.end;
    final selected = text.substring(start, end);

    // Unwrap if the surrounding text already matches prefix/suffix.
    if (start >= prefix.length &&
        end + suffix.length <= text.length &&
        text.substring(start - prefix.length, start) == prefix &&
        text.substring(end, end + suffix.length) == suffix) {
      final newText = text.replaceRange(
        start - prefix.length,
        end + suffix.length,
        selected,
      );
      return value.copyWith(
        text: newText,
        selection: TextSelection(
          baseOffset: start - prefix.length,
          extentOffset: end - prefix.length,
        ),
        composing: TextRange.empty,
      );
    }

    // Unwrap if the selection itself includes prefix and suffix.
    if (selected.length >= prefix.length + suffix.length &&
        selected.startsWith(prefix) &&
        selected.endsWith(suffix)) {
      final inner = selected.substring(
        prefix.length,
        selected.length - suffix.length,
      );
      final newText = text.replaceRange(start, end, inner);
      return value.copyWith(
        text: newText,
        selection: TextSelection(
          baseOffset: start,
          extentOffset: start + inner.length,
        ),
        composing: TextRange.empty,
      );
    }

    if (selected.isEmpty) {
      final insertion = '$prefix$placeholder$suffix';
      final newText = text.replaceRange(start, end, insertion);
      return value.copyWith(
        text: newText,
        selection: TextSelection(
          baseOffset: start + prefix.length,
          extentOffset: start + prefix.length + placeholder.length,
        ),
        composing: TextRange.empty,
      );
    }

    final replacement = '$prefix$selected$suffix';
    final newText = text.replaceRange(start, end, replacement);
    return value.copyWith(
      text: newText,
      selection: TextSelection(
        baseOffset: start + prefix.length,
        extentOffset: start + prefix.length + selected.length,
      ),
      composing: TextRange.empty,
    );
  }

  /// Toggles or updates a Markdown line prefix across the selected lines.
  static TextEditingValue toggleLinePrefix(
    TextEditingValue value,
    String prefix,
  ) {
    final text = value.text;
    final sel = _normalizedSelection(value);

    final lineStart = _findLineStart(text, sel.start);
    final lineEnd = _findLineEnd(text, sel.end);
    final block = text.substring(lineStart, lineEnd);
    final lines = block.split('\n');

    final isHeading = headingPrefixes.contains(prefix);
    final isNumbered = prefix == '1. ';

    final updatedLines = <String>[];
    if (isHeading) {
      final headingRegex = RegExp(r'^#{1,6}\s+');
      for (final line in lines) {
        final match = headingRegex.firstMatch(line);
        if (match != null) {
          final existing = match.group(0)!;
          final stripped = line.substring(existing.length);
          updatedLines.add(existing == prefix ? stripped : '$prefix$stripped');
        } else {
          updatedLines.add('$prefix$line');
        }
      }
    } else if (isNumbered) {
      final numRegex = RegExp(r'^\d+\.\s+');
      final allNumbered = lines.every((l) => numRegex.hasMatch(l));
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (allNumbered) {
          updatedLines.add(line.replaceFirst(numRegex, ''));
        } else {
          final stripped = line.replaceFirst(numRegex, '');
          updatedLines.add('${i + 1}. $stripped');
        }
      }
    } else {
      final allHave = lines.every((l) => l.startsWith(prefix));
      for (final line in lines) {
        if (allHave) {
          updatedLines.add(line.substring(prefix.length));
        } else {
          updatedLines.add('$prefix$line');
        }
      }
    }

    final replacement = updatedLines.join('\n');
    final newText = text.replaceRange(lineStart, lineEnd, replacement);
    final delta = replacement.length - block.length;
    final TextSelection nextSelection;
    if (sel.isCollapsed) {
      final newCursor = math.max(lineStart, sel.end + delta);
      nextSelection = TextSelection.collapsed(
        offset: math.min(newText.length, newCursor),
      );
    } else {
      nextSelection = TextSelection(
        baseOffset: lineStart,
        extentOffset: lineStart + replacement.length,
      );
    }

    return value.copyWith(
      text: newText,
      selection: nextSelection,
      composing: TextRange.empty,
    );
  }

  /// Inserts a fenced Markdown code block around the selection or at cursor.
  static TextEditingValue insertCodeBlock(TextEditingValue value) {
    final text = value.text;
    final sel = _normalizedSelection(value);
    final selected = text.substring(sel.start, sel.end);
    final body = selected.isEmpty ? 'code' : selected;
    final needsLeadingNewline =
        sel.start > 0 && text[sel.start - 1] != '\n';
    final prefix = needsLeadingNewline ? '\n```\n' : '```\n';
    const suffix = '\n```\n';
    final replacement = '$prefix$body$suffix';

    final newText = text.replaceRange(sel.start, sel.end, replacement);
    return value.copyWith(
      text: newText,
      selection: TextSelection(
        baseOffset: sel.start + prefix.length,
        extentOffset: sel.start + prefix.length + body.length,
      ),
      composing: TextRange.empty,
    );
  }

  /// Inserts a Markdown link `[label](https://)` around the selection.
  static TextEditingValue insertLink(TextEditingValue value) {
    final text = value.text;
    final sel = _normalizedSelection(value);
    final selected = text.substring(sel.start, sel.end);
    final label = selected.isEmpty ? 'link text' : selected;
    const url = 'https://';
    final replacement = '[$label]($url)';
    final newText = text.replaceRange(sel.start, sel.end, replacement);

    if (selected.isEmpty) {
      return value.copyWith(
        text: newText,
        selection: TextSelection(
          baseOffset: sel.start + 1,
          extentOffset: sel.start + 1 + label.length,
        ),
        composing: TextRange.empty,
      );
    }

    final urlStart = sel.start + label.length + 3;
    return value.copyWith(
      text: newText,
      selection: TextSelection(
        baseOffset: urlStart,
        extentOffset: urlStart + url.length,
      ),
      composing: TextRange.empty,
    );
  }

  /// Inserts a horizontal rule on its own line.
  static TextEditingValue insertHorizontalRule(TextEditingValue value) {
    final text = value.text;
    final sel = _normalizedSelection(value);
    final needsLeading = sel.start > 0 && text[sel.start - 1] != '\n';
    final insertion = '${needsLeading ? '\n' : ''}---\n';
    final newText = text.replaceRange(sel.start, sel.end, insertion);
    return value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(
        offset: sel.start + insertion.length,
      ),
      composing: TextRange.empty,
    );
  }

  static TextSelection _normalizedSelection(TextEditingValue value) {
    if (!value.selection.isValid) {
      final len = value.text.length;
      return TextSelection.collapsed(offset: len);
    }
    final start = math.max(0, math.min(value.selection.start, value.selection.end));
    final end = math.min(
      value.text.length,
      math.max(value.selection.start, value.selection.end),
    );
    return TextSelection(baseOffset: start, extentOffset: end);
  }

  static int _findLineStart(String text, int offset) {
    if (offset <= 0) return 0;
    final prevNewline = text.lastIndexOf('\n', offset - 1);
    return prevNewline == -1 ? 0 : prevNewline + 1;
  }

  static int _findLineEnd(String text, int offset) {
    if (offset >= text.length) return text.length;
    final nextNewline = text.indexOf('\n', offset);
    return nextNewline == -1 ? text.length : nextNewline;
  }
}
