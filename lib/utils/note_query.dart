import 'package:notes/models/note.dart';

enum NoteSortOrder {
  updatedNewest('Newest'),
  updatedOldest('Oldest'),
  titleAsc('Title A–Z'),
  wordCountDesc('Longest');

  final String label;
  const NoteSortOrder(this.label);
}

/// Filters and sorts notes cleanly in memory without requiring composite
/// Firestore indexes.
class NoteQuery {
  static List<String> extractCategories(List<Note> notes) {
    final set = <String>{};
    for (final note in notes) {
      if (note.category.trim().isNotEmpty) {
        set.add(note.category.trim());
      }
    }
    final sorted = set.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return sorted;
  }

  static List<Note> filterAndSort(
    List<Note> notes, {
    String searchQuery = '',
    String? categoryFilter,
    NoteSortOrder sortOrder = NoteSortOrder.updatedNewest,
  }) {
    final q = searchQuery.trim().toLowerCase();
    final filtered = notes.where((note) {
      if (categoryFilter != null &&
          categoryFilter.isNotEmpty &&
          note.category.toLowerCase() != categoryFilter.toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return note.title.toLowerCase().contains(q) ||
          note.content.toLowerCase().contains(q) ||
          note.category.toLowerCase().contains(q);
    }).toList();

    filtered.sort((a, b) {
      switch (sortOrder) {
        case NoteSortOrder.updatedNewest:
          return b.updatedAt.compareTo(a.updatedAt);
        case NoteSortOrder.updatedOldest:
          return a.updatedAt.compareTo(b.updatedAt);
        case NoteSortOrder.titleAsc:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case NoteSortOrder.wordCountDesc:
          return b.wordCount.compareTo(a.wordCount);
      }
    });

    return filtered;
  }
}
