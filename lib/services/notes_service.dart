import 'package:notes/models/note.dart';

/// Abstraction over Firestore note persistence supporting both FlutterFire
/// streams and Linux REST synchronization.
abstract class NotesService {
  Stream<List<Note>> watchNotes(String userId);

  Stream<Note?> watchNote(String noteId);

  Future<Note> createNote({
    required String userId,
    required String title,
    required String content,
    required int color,
    bool isPinned = false,
    String category = '',
  });

  Future<void> updateNote(Note note);

  Future<void> deleteNote(String noteId);
}
