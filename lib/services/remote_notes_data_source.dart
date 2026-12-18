import 'package:notes/models/note.dart';

/// Exception thrown by a [RemoteNotesDataSource] when a cloud read or write
/// cannot complete.
class RemoteSyncException implements Exception {
  final String message;
  final bool isTransientNetwork;

  const RemoteSyncException(
    this.message, {
    this.isTransientNetwork = false,
  });

  @override
  String toString() => message;
}

/// Abstraction over cloud note storage (FlutterFire on Android/Web/Apple/Windows
/// or Firestore REST on Linux desktop).
///
/// One-shot fetches and mutations MUST throw on failure rather than swallowing
/// errors so the offline outbox retains pending changes safely.
abstract class RemoteNotesDataSource {
  /// Fetches all cloud notes currently stored for [userId].
  Future<List<Note>> fetchNotes(String userId);

  /// Emits cloud note snapshots for [userId].
  Stream<List<Note>> watchRemoteNotes(String userId);

  /// Creates or overwrites a cloud note at its client-assigned [Note.id].
  Future<void> upsertRemoteNote(Note note);

  /// Deletes the cloud note identified by [noteId] (idempotent if absent).
  Future<void> deleteRemoteNote(String noteId);
}
