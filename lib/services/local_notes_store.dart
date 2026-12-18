import 'package:notes/models/note.dart';
import 'package:notes/services/local_notes_db_stub.dart'
    if (dart.library.io) 'package:notes/services/local_notes_db_io.dart'
    if (dart.library.js_interop) 'package:notes/services/local_notes_db_web.dart';
import 'package:sembast/sembast_memory.dart';

/// Transactional local database store backed by Sembast (native file DB on
/// mobile/desktop, IndexedDB on Web, in-memory DB for tests).
///
/// Records are isolated in separate Sembast stores by workspace namespace:
/// `guest` for unsigned-in local notes and `user_<uid>` for authenticated accounts.
class LocalNotesStore {
  static const String defaultDbName = 'markdown_editor_notes_v1.db';
  static const String guestNamespace = 'guest';

  final Database _db;

  LocalNotesStore._(this._db);

  static String namespaceForUser(String? userId) {
    if (userId == null || userId.isEmpty || userId == Note.guestUserId) {
      return guestNamespace;
    }
    return 'user_$userId';
  }

  static Future<LocalNotesStore> open({String dbName = defaultDbName}) async {
    final db = await openPlatformNotesDatabase(dbName);
    return LocalNotesStore._(db);
  }

  static Future<LocalNotesStore> openInMemory({String? dbName}) async {
    final factory = newDatabaseFactoryMemory();
    final db = await factory.openDatabase(dbName ?? 'in_memory_notes.db');
    return LocalNotesStore._(db);
  }

  StoreRef<String, Map<String, Object?>> _storeFor(String namespace) {
    return stringMapStoreFactory.store('notes_$namespace');
  }

  Future<void> close() => _db.close();

  Stream<List<Note>> watchVisibleNotes(String namespace) {
    final store = _storeFor(namespace);
    return store.query().onSnapshots(_db).map((snapshots) {
      final notes = <Note>[];
      for (final snap in snapshots) {
        final record = LocalNoteRecord.fromJson(snap.key, snap.value);
        if (!record.isDeleted && record.syncStatus != SyncStatus.pendingDelete) {
          notes.add(record.note);
        }
      }
      return notes;
    });
  }

  Stream<Note?> watchVisibleNote(String namespace, String noteId) {
    final store = _storeFor(namespace);
    return store.record(noteId).onSnapshot(_db).map((snap) {
      if (snap == null) return null;
      final record = LocalNoteRecord.fromJson(snap.key, snap.value);
      if (record.isDeleted || record.syncStatus == SyncStatus.pendingDelete) {
        return null;
      }
      return record.note;
    });
  }

  Future<List<LocalNoteRecord>> getAllRecords(String namespace) async {
    final store = _storeFor(namespace);
    final snapshots = await store.find(_db);
    return snapshots
        .map((snap) => LocalNoteRecord.fromJson(snap.key, snap.value))
        .toList();
  }

  Future<List<Note>> getVisibleNotes(String namespace) async {
    final all = await getAllRecords(namespace);
    return all
        .where((r) => !r.isDeleted && r.syncStatus != SyncStatus.pendingDelete)
        .map((r) => r.note)
        .toList();
  }

  Future<LocalNoteRecord?> getRecord(String namespace, String noteId) async {
    final store = _storeFor(namespace);
    final value = await store.record(noteId).get(_db);
    if (value == null) return null;
    return LocalNoteRecord.fromJson(noteId, value);
  }

  Future<void> upsertRecord(String namespace, LocalNoteRecord record) async {
    final store = _storeFor(namespace);
    await store.record(record.note.id).put(_db, record.toJson());
  }

  Future<void> upsertAll(
    String namespace,
    List<LocalNoteRecord> records,
  ) async {
    if (records.isEmpty) return;
    final store = _storeFor(namespace);
    await _db.transaction((txn) async {
      for (final record in records) {
        await store.record(record.note.id).put(txn, record.toJson());
      }
    });
  }

  Future<void> deleteRecordPermanently(String namespace, String noteId) async {
    final store = _storeFor(namespace);
    await store.record(noteId).delete(_db);
  }

  Future<void> clearNamespace(String namespace) async {
    final store = _storeFor(namespace);
    await store.delete(_db);
  }

  Future<int> countVisibleNotes(String namespace) async {
    final visible = await getVisibleNotes(namespace);
    return visible.length;
  }

  Future<int> countPendingSync(String namespace) async {
    final all = await getAllRecords(namespace);
    return all.where((r) => r.isPendingSync).length;
  }
}
