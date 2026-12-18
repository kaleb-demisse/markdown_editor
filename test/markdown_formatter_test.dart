import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notes/models/note.dart';
import 'package:notes/utils/markdown_formatter.dart';
import 'package:notes/utils/note_query.dart';

void main() {
  group('MarkdownFormatter', () {
    test('wrapSelection wraps and unwraps selected text', () {
      const initial = TextEditingValue(
        text: 'hello world',
        selection: TextSelection(baseOffset: 6, extentOffset: 11),
      );

      final bolded = MarkdownFormatter.wrapSelection(
        initial,
        prefix: '**',
        suffix: '**',
      );
      expect(bolded.text, 'hello **world**');
      expect(bolded.selection.baseOffset, 8);
      expect(bolded.selection.extentOffset, 13);

      final unbolded = MarkdownFormatter.wrapSelection(
        bolded,
        prefix: '**',
        suffix: '**',
      );
      expect(unbolded.text, 'hello world');
    });

    test('wrapSelection inserts placeholder on collapsed cursor', () {
      const initial = TextEditingValue(
        text: 'hi ',
        selection: TextSelection.collapsed(offset: 3),
      );

      final res = MarkdownFormatter.wrapSelection(
        initial,
        prefix: '*',
        suffix: '*',
        placeholder: 'italic',
      );
      expect(res.text, 'hi *italic*');
      expect(res.selection.baseOffset, 4);
      expect(res.selection.extentOffset, 10);
    });

    test('toggleLinePrefix replaces heading level cleanly and toggles off', () {
      const initial = TextEditingValue(
        text: 'Title line',
        selection: TextSelection.collapsed(offset: 5),
      );

      final h1 = MarkdownFormatter.toggleLinePrefix(initial, '# ');
      expect(h1.text, '# Title line');

      final h2 = MarkdownFormatter.toggleLinePrefix(h1, '## ');
      expect(h2.text, '## Title line');

      final plain = MarkdownFormatter.toggleLinePrefix(h2, '## ');
      expect(plain.text, 'Title line');
    });

    test('toggleLinePrefix numbers multiple selected lines', () {
      const initial = TextEditingValue(
        text: 'first\nsecond\nthird',
        selection: TextSelection(baseOffset: 0, extentOffset: 18),
      );

      final numbered = MarkdownFormatter.toggleLinePrefix(initial, '1. ');
      expect(numbered.text, '1. first\n2. second\n3. third');

      final unnumbered = MarkdownFormatter.toggleLinePrefix(numbered, '1. ');
      expect(unnumbered.text, 'first\nsecond\nthird');
    });

    test('insertLink wraps selection and selects URL', () {
      const initial = TextEditingValue(
        text: 'Read docs',
        selection: TextSelection(baseOffset: 5, extentOffset: 9),
      );

      final linked = MarkdownFormatter.insertLink(initial);
      expect(linked.text, 'Read [docs](https://)');
      expect(linked.text.substring(linked.selection.start, linked.selection.end),
          'https://');
    });
  });

  group('NoteQuery', () {
    final baseTime = DateTime(2026, 12, 1, 10);
    final notes = [
      Note(
        id: '1',
        userId: 'u1',
        title: 'Beta Plan',
        content: 'Short note',
        date: '2026-12-01',
        createdAt: baseTime,
        updatedAt: baseTime,
        category: 'Work',
      ),
      Note(
        id: '2',
        userId: 'u1',
        title: 'Alpha Essay',
        content: 'A much longer essay with several distinct words inside it.',
        date: '2026-12-03',
        createdAt: baseTime.add(const Duration(days: 2)),
        updatedAt: baseTime.add(const Duration(days: 2)),
        category: 'Personal',
      ),
    ];

    test('filters by query and category and sorts accurately', () {
      expect(NoteQuery.extractCategories(notes), ['Personal', 'Work']);

      final byTitle = NoteQuery.filterAndSort(
        notes,
        sortOrder: NoteSortOrder.titleAsc,
      );
      expect(byTitle.map((n) => n.id).toList(), ['2', '1']);

      final workOnly = NoteQuery.filterAndSort(
        notes,
        categoryFilter: 'Work',
      );
      expect(workOnly.map((n) => n.id).toList(), ['1']);

      final searched = NoteQuery.filterAndSort(
        notes,
        searchQuery: 'essay',
      );
      expect(searched.map((n) => n.id).toList(), ['2']);
    });
  });
}
