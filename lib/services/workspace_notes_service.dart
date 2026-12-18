import 'package:notes/models/note.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/local_notes_service.dart';
import 'package:notes/services/notes_service.dart';

/// Routes notes operations to the local guest store when signed out, and to
/// the cloud backend when signed in.
class WorkspaceNotesService implements NotesService {
  final AuthService _auth;
  final LocalNotesService _local;
  final NotesService _remote;

  const WorkspaceNotesService({
    required AuthService auth,
    required LocalNotesService local,
    required NotesService remote,
  }) : this._internal(auth: auth, local: local, remote: remote);

  const WorkspaceNotesService._internal({
    required this._auth,
    required this._local,
    required this._remote,
  });

  bool _isGuestUserId(String userId) =>
      userId.isEmpty || userId == Note.guestUserId;

  @override
  Stream<List<Note>> watchNotes(String userId) {
    if (_isGuestUserId(userId)) {
      return _local.watchNotes(Note.guestUserId);
    }
    return _remote.watchNotes(userId);
  }

  @override
  Stream<Note?> watchNote(String noteId) {
    final user = _auth.currentUser;
    if (user == null) {
      return _local.watchNoteForUser(Note.guestUserId, noteId);
    }
    return _remote.watchNote(noteId);
  }

  @override
  Future<Note> createNote({
    required String userId,
    required String title,
    required String content,
    required int color,
    bool isPinned = false,
    String category = '',
  }) {
    if (_isGuestUserId(userId)) {
      return _local.createNote(
        userId: Note.guestUserId,
        title: title,
        content: content,
        color: color,
        isPinned: isPinned,
        category: category,
      );
    }
    return _remote.createNote(
      userId: userId,
      title: title,
      content: content,
      color: color,
      isPinned: isPinned,
      category: category,
    );
  }

  @override
  Future<void> updateNote(Note note) {
    if (_isGuestUserId(note.userId)) {
      return _local.updateNote(note);
    }
    return _remote.updateNote(note);
  }

  @override
  Future<void> deleteNote(String noteId) {
    final user = _auth.currentUser;
    if (user == null) {
      return _local.deleteNote(noteId);
    }
    return _remote.deleteNote(noteId);
  }
}
