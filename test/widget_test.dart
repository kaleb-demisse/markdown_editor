import 'package:flutter_test/flutter_test.dart';
import 'package:notes/models/note.dart';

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
}
