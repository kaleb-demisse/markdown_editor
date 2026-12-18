import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/local_notes_service.dart';
import 'package:notes/services/local_notes_store.dart';
import 'package:path/path.dart' as p;
import 'package:sembast/sembast_io.dart';

void main() {
  test('LocalNotesStore persists notes in memory and isolates namespaces',
      () async {
    final store = await LocalNotesStore.openInMemory(dbName: 'test_mem_1.db');
    final localNotes = LocalNotesService(store);

    final guestNote = await localNotes.createNote(
      userId: Note.guestUserId,
      title: 'Offline Guest Draft',
      content: 'Written without an account.',
      color: Note.defaultColorIndex,
      isPinned: true,
      category: 'Personal',
    );

    expect(guestNote.id.length, 20);
    expect(guestNote.userId, Note.guestUserId);

    final guestVisible =
        await store.getVisibleNotes(LocalNotesStore.guestNamespace);
    final userVisible =
        await store.getVisibleNotes(LocalNotesStore.namespaceForUser('u1'));

    expect(guestVisible.length, 1);
    expect(guestVisible.first.title, 'Offline Guest Draft');
    expect(userVisible, isEmpty);

    await localNotes.updateNote(
      guestNote.copyWith(title: 'Updated Guest Draft', content: 'Edited.'),
    );
    final updated =
        await store.getVisibleNotes(LocalNotesStore.guestNamespace);
    expect(updated.single.title, 'Updated Guest Draft');

    await localNotes.deleteNote(guestNote.id);
    final afterDelete =
        await store.getVisibleNotes(LocalNotesStore.guestNamespace);
    expect(afterDelete, isEmpty);

    await store.close();
  });

  test('LocalNotesStore file DB survives closing and reopening', () async {
    final tempDir = await Directory.systemTemp.createTemp('notes_db_test_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final dbPath = p.join(tempDir.path, 'notes.db');
    final db1 = await databaseFactoryIo.openDatabase(dbPath);
    final storeRef = stringMapStoreFactory.store('notes_guest');
    final now = DateTime(2026, 12, 18, 12, 0);
    final record = LocalNoteRecord(
      note: Note(
        id: 'doc12345678901234567',
        userId: Note.guestUserId,
        title: 'Persisted Note',
        content: 'Saved to disk.',
        date: '2026-12-18',
        color: Note.defaultColorIndex,
        createdAt: now,
        updatedAt: now,
      ),
      syncStatus: SyncStatus.localOnly,
    );
    await storeRef.record(record.note.id).put(db1, record.toJson());
    await db1.close();

    final db2 = await databaseFactoryIo.openDatabase(dbPath);
    final reloadedMap = await storeRef.record('doc12345678901234567').get(db2);
    expect(reloadedMap, isNotNull);
    final reloaded = LocalNoteRecord.fromJson(
      'doc12345678901234567',
      reloadedMap!,
    );
    expect(reloaded.note.title, 'Persisted Note');
    expect(reloaded.note.content, 'Saved to disk.');
    await db2.close();
  });
}
