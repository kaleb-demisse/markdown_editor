import 'package:notes/models/note.dart';
import 'package:notes/services/local_notes_store.dart';
import 'package:notes/services/notes_service.dart';

/// Offline-first local [NotesService] implementation backed by [LocalNotesStore].
class LocalNotesService implements NotesService {
  final LocalNotesStore _store;

  const LocalNotesService(this._store);

  @override
  Stream<List<Note>> watchNotes(String userId) {
    final ns = LocalNotesStore.namespaceForUser(userId);
    return _store.watchVisibleNotes(ns);
  }

  @override
  Stream<Note?> watchNote(String noteId) {
    return _store.watchVisibleNote(LocalNotesStore.guestNamespace, noteId);
  }

  Stream<Note?> watchNoteForUser(String userId, String noteId) {
    final ns = LocalNotesStore.namespaceForUser(userId);
    return _store.watchVisibleNote(ns, noteId);
  }

  @override
  Future<Note> createNote({
    required String userId,
    required String title,
    required String content,
    required int color,
    bool isPinned = false,
    String category = '',
  }) async {
    final now = DateTime.now();
    final note = Note(
      id: NoteIdGenerator.generate(),
      userId: userId,
      title: title,
      content: content,
      date: Note.formatDate(now),
      color: color,
      createdAt: now,
      updatedAt: now,
      isPinned: isPinned,
      category: category,
    );
    final ns = LocalNotesStore.namespaceForUser(userId);
    await _store.upsertRecord(
      ns,
      LocalNoteRecord(
        note: note,
        syncStatus: SyncStatus.localOnly,
      ),
    );
    return note;
  }

  @override
  Future<void> updateNote(Note note) async {
    final now = DateTime.now();
    final updated = note.copyWith(
      date: Note.formatDate(now),
      updatedAt: now,
    );
    final ns = LocalNotesStore.namespaceForUser(note.userId);
    final existing = await _store.getRecord(ns, note.id);
    await _store.upsertRecord(
      ns,
      LocalNoteRecord(
        note: updated,
        syncStatus: existing?.syncStatus ?? SyncStatus.localOnly,
        lastSyncedAt: existing?.lastSyncedAt,
      ),
    );
  }

  @override
  Future<void> deleteNote(String noteId) async {
    await _store.deleteRecordPermanently(
      LocalNotesStore.guestNamespace,
      noteId,
    );
  }
}
