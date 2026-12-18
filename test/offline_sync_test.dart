import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/connectivity_monitor.dart';
import 'package:notes/services/local_notes_store.dart';
import 'package:notes/services/remote_notes_data_source.dart';
import 'package:notes/services/syncing_notes_repository.dart';

class _TestAuthService implements AuthService {
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  _TestAuthService({AuthUser? initialUser}) : _user = initialUser;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  Future<void> initialize() async {}

  void setUser(AuthUser? user) {
    _user = user;
    _controller.add(user);
  }

  @override
  Future<AuthUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final user = AuthUser(uid: 'uid_existing', email: email);
    setUser(user);
    return user;
  }

  @override
  Future<AuthUser> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final user = AuthUser(uid: 'uid_new', email: email);
    setUser(user);
    return user;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> signOut() async {
    setUser(null);
  }

  @override
  Future<void> deleteAccount() async {
    setUser(null);
  }
}

class _FakeRemoteDataSource implements RemoteNotesDataSource {
  final StreamController<List<Note>> _controller =
      StreamController<List<Note>>.broadcast();
  final Map<String, Note> _remoteById = {};
  bool shouldFail = false;
  int upsertCalls = 0;
  int deleteCalls = 0;

  void seed(List<Note> notes) {
    for (final note in notes) {
      _remoteById[note.id] = note;
    }
  }

  void pushServerUpdate(Note note) {
    _remoteById[note.id] = note;
    _controller.add(
      _remoteById.values.where((n) => n.userId == note.userId).toList(),
    );
  }

  List<Note> notesForUser(String userId) =>
      _remoteById.values.where((n) => n.userId == userId).toList();

  @override
  Future<List<Note>> fetchNotes(String userId) async {
    if (shouldFail) {
      throw const RemoteSyncException('Network unavailable',
          isTransientNetwork: true);
    }
    return notesForUser(userId);
  }

  @override
  Stream<List<Note>> watchRemoteNotes(String userId) {
    return _controller.stream
        .map((list) => list.where((n) => n.userId == userId).toList());
  }

  @override
  Future<void> upsertRemoteNote(Note note) async {
    upsertCalls++;
    if (shouldFail) {
      throw const RemoteSyncException('Network unavailable',
          isTransientNetwork: true);
    }
    _remoteById[note.id] = note;
  }

  @override
  Future<void> deleteRemoteNote(String noteId) async {
    deleteCalls++;
    if (shouldFail) {
      throw const RemoteSyncException('Network unavailable',
          isTransientNetwork: true);
    }
    _remoteById.remove(noteId);
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  test(
      'Offline CRUD while signed in queues outbox mutations and flushes idempotently on reconnect',
      () async {
    final store = await LocalNotesStore.openInMemory(dbName: 'sync_outbox.db');
    final auth =
        _TestAuthService(initialUser: const AuthUser(uid: 'u1', email: 'a@b.c'));
    final remote = _FakeRemoteDataSource();
    final syncedRemoteNote = Note(
      id: 'remote_1',
      userId: 'u1',
      title: 'Existing Cloud Note',
      content: 'Original cloud body',
      date: '2026-12-17',
      color: Note.defaultColorIndex,
      createdAt: DateTime.utc(2026, 12, 17, 10),
      updatedAt: DateTime.utc(2026, 12, 17, 10),
    );
    final deleteTargetNote = Note(
      id: 'remote_2',
      userId: 'u1',
      title: 'Note To Delete Offline',
      content: 'Will be tombstoned offline',
      date: '2026-12-17',
      color: Note.defaultColorIndex,
      createdAt: DateTime.utc(2026, 12, 17, 9),
      updatedAt: DateTime.utc(2026, 12, 17, 9),
    );
    remote.seed([syncedRemoteNote, deleteTargetNote]);

    final connectivity = InMemoryConnectivityMonitor(initialOnline: true);
    final repo = SyncingNotesRepository(
      store: store,
      remote: remote,
      connectivity: connectivity,
      auth: auth,
      periodicSyncInterval: Duration.zero,
    );
    addTearDown(() async {
      repo.dispose();
      connectivity.dispose();
      remote.dispose();
      await store.close();
    });

    // Initial online sync pulls both existing remote notes.
    await repo.syncNow();
    final ns = LocalNotesStore.namespaceForUser('u1');
    expect((await store.getVisibleNotes(ns)).length, 2);
    expect(repo.syncState.value.phase, SyncPhase.idle);
    expect(repo.syncState.value.pendingCount, 0);

    // Go offline -> create 1 note, update 1 existing note, delete 1 existing note.
    connectivity.setOnline(false);
    await Future<void>.delayed(Duration.zero);
    expect(repo.syncState.value.phase, SyncPhase.offline);

    final offlineCreated = await repo.createNote(
      userId: 'u1',
      title: 'Offline Created',
      content: 'Body offline',
      color: 2,
    );
    await repo.updateNote(
      syncedRemoteNote.copyWith(title: 'Updated Offline'),
    );
    await repo.deleteNote(deleteTargetNote.id);

    // Visible notes immediately reflect optimistic state (2 notes: created + updated).
    final visibleOffline = await store.getVisibleNotes(ns);
    expect(visibleOffline.length, 2);
    expect(
      visibleOffline.map((n) => n.title),
      containsAll(['Offline Created', 'Updated Offline']),
    );

    // All 3 mutations remain safely queued while offline.
    expect(await store.countPendingSync(ns), 3);
    expect(repo.syncState.value.pendingCount, 3);

    // Simulate transient server error even when radio comes back, then recover.
    remote.shouldFail = true;
    connectivity.setOnline(true);
    await repo.syncNow();
    expect(repo.syncState.value.phase, SyncPhase.error);
    expect(await store.countPendingSync(ns), 3);

    // Retry once server recovers -> idempotent flush clears all pending state.
    remote.shouldFail = false;
    await repo.syncNow();
    expect(repo.syncState.value.phase, SyncPhase.idle);
    expect(repo.syncState.value.pendingCount, 0);
    expect(await store.countPendingSync(ns), 0);

    // Remote state matches exact 2 notes using client-assigned IDs.
    final remoteNotes = remote.notesForUser('u1');
    expect(remoteNotes.length, 2);
    expect(remoteNotes.any((n) => n.id == offlineCreated.id), isTrue);
    expect(remoteNotes.any((n) => n.id == deleteTargetNote.id), isFalse);
    expect(
      remoteNotes.firstWhere((n) => n.id == syncedRemoteNote.id).title,
      'Updated Offline',
    );
  });

  test(
      'Remote watch snapshot does not clobber unpushed local pendingUpdate edits',
      () async {
    final store = await LocalNotesStore.openInMemory(dbName: 'sync_dirty.db');
    final auth =
        _TestAuthService(initialUser: const AuthUser(uid: 'u1', email: 'a@b.c'));
    final remote = _FakeRemoteDataSource();
    final baseNote = Note(
      id: 'shared_1',
      userId: 'u1',
      title: 'Initial Title',
      content: 'Initial Content',
      date: '2026-12-18',
      color: Note.defaultColorIndex,
      createdAt: DateTime.utc(2026, 12, 18, 10),
      updatedAt: DateTime.utc(2026, 12, 18, 10),
    );
    remote.seed([baseNote]);

    final connectivity = InMemoryConnectivityMonitor(initialOnline: true);
    final repo = SyncingNotesRepository(
      store: store,
      remote: remote,
      connectivity: connectivity,
      auth: auth,
      periodicSyncInterval: Duration.zero,
    );
    addTearDown(() async {
      repo.dispose();
      connectivity.dispose();
      remote.dispose();
      await store.close();
    });

    await repo.syncNow();

    // Go offline and make an unpushed local update.
    connectivity.setOnline(false);
    await Future<void>.delayed(Duration.zero);
    await repo.updateNote(baseNote.copyWith(title: 'Local Unpushed Edit'));

    // Passive stale remote push arrives while local edit is dirty.
    remote.pushServerUpdate(
      baseNote.copyWith(
        title: 'Stale Server Copy',
        updatedAt: DateTime.utc(2026, 12, 18, 12),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final ns = LocalNotesStore.namespaceForUser('u1');
    final local = await store.getRecord(ns, baseNote.id);
    expect(local?.note.title, 'Local Unpushed Edit');
    expect(local?.syncStatus, SyncStatus.pendingUpdate);
  });

  test(
      'Guest -> Existing Account merge deduplicates exact matches and renames title collisions',
      () async {
    final store = await LocalNotesStore.openInMemory(dbName: 'sync_merge.db');
    final auth = _TestAuthService(initialUser: null);
    final remote = _FakeRemoteDataSource();
    remote.seed([
      Note(
        id: 'acc_1',
        userId: 'uid_existing',
        title: 'Groceries',
        content: 'Milk\nBread',
        date: '2026-12-18',
        color: Note.defaultColorIndex,
        createdAt: DateTime.utc(2026, 12, 18, 8),
        updatedAt: DateTime.utc(2026, 12, 18, 8),
      ),
      Note(
        id: 'acc_2',
        userId: 'uid_existing',
        title: 'Roadmap',
        content: 'Server Q1 plan',
        date: '2026-12-18',
        color: Note.defaultColorIndex,
        createdAt: DateTime.utc(2026, 12, 18, 8),
        updatedAt: DateTime.utc(2026, 12, 18, 8),
      ),
      Note(
        id: 'acc_3',
        userId: 'uid_existing',
        title: 'Roadmap (Local)',
        content: 'Previous conflict copy',
        date: '2026-12-18',
        color: Note.defaultColorIndex,
        createdAt: DateTime.utc(2026, 12, 18, 8),
        updatedAt: DateTime.utc(2026, 12, 18, 8),
      ),
    ]);

    final connectivity = InMemoryConnectivityMonitor(initialOnline: true);
    final repo = SyncingNotesRepository(
      store: store,
      remote: remote,
      connectivity: connectivity,
      auth: auth,
      periodicSyncInterval: Duration.zero,
    );
    addTearDown(() async {
      repo.dispose();
      connectivity.dispose();
      remote.dispose();
      await store.close();
    });

    // Create 3 guest notes: exact duplicate, title collision, and brand new note.
    await repo.createNote(
      userId: Note.guestUserId,
      title: 'Groceries',
      content: '  Milk\nBread  ',
      color: Note.defaultColorIndex,
    );
    await repo.createNote(
      userId: Note.guestUserId,
      title: 'Roadmap',
      content: 'Offline guest ideas',
      color: Note.defaultColorIndex,
    );
    await repo.createNote(
      userId: Note.guestUserId,
      title: 'Book Quotes',
      content: 'Simplicity is prerequisite for reliability.',
      color: 1,
    );

    expect(await repo.countGuestNotes(), 3);

    // User signs into existing account and merges guest notes.
    final signedIn = await auth.signInWithEmailAndPassword(
      email: 'existing@example.com',
      password: 'password',
    );
    await repo.setActiveUser(signedIn.uid);
    final mergeResult = await repo.mergeGuestNotesInto(signedIn.uid);
    await repo.syncNow();

    expect(mergeResult.skippedDuplicateCount, 1);
    expect(mergeResult.renamedCount, 1);
    expect(mergeResult.mergedCount, 2);

    // Guest namespace is cleared only after durable commit.
    expect(await repo.countGuestNotes(), 0);

    // Account now contains original 3 + 2 promoted = 5 notes (no overwrite).
    final userNotes =
        await store.getVisibleNotes(LocalNotesStore.namespaceForUser(signedIn.uid));
    expect(userNotes.length, 5);
    expect(
      userNotes.map((n) => n.title),
      containsAll([
        'Groceries',
        'Roadmap',
        'Roadmap (Local)',
        'Roadmap (Local 2)',
        'Book Quotes',
      ]),
    );

    // Promoted notes also flushed to remote cloud store.
    expect(remote.notesForUser(signedIn.uid).length, 5);
  });

  test(
      'Safe sign-out flushes when online, warns when offline, and optionally saves unsynced edits to guest',
      () async {
    final store = await LocalNotesStore.openInMemory(dbName: 'sync_signout.db');
    final auth =
        _TestAuthService(initialUser: const AuthUser(uid: 'u1', email: 'a@b.c'));
    final remote = _FakeRemoteDataSource();
    final connectivity = InMemoryConnectivityMonitor(initialOnline: true);
    final repo = SyncingNotesRepository(
      store: store,
      remote: remote,
      connectivity: connectivity,
      auth: auth,
      periodicSyncInterval: Duration.zero,
    );
    addTearDown(() async {
      repo.dispose();
      connectivity.dispose();
      remote.dispose();
      await store.close();
    });

    await repo.createNote(
      userId: 'u1',
      title: 'Synced Cloud Note',
      content: 'Uploaded while online',
      color: Note.defaultColorIndex,
    );
    await repo.syncNow();
    expect((await repo.prepareSignOut()).requiresDecision, isFalse);

    // Disconnect and create an offline edit.
    connectivity.setOnline(false);
    await Future<void>.delayed(Duration.zero);

    await repo.createNote(
      userId: 'u1',
      title: 'Pending Airplane Note',
      content: 'Must not be lost on logout',
      color: Note.defaultColorIndex,
    );

    final prep = await repo.prepareSignOut();
    expect(prep.requiresDecision, isTrue);
    expect(prep.pendingCount, 1);

    // Complete sign-out while preserving unsynced edits to local guest store.
    await repo.completeSignOut(copyUnsyncedToGuest: true);

    expect(auth.currentUser, isNull);
    expect(repo.syncState.value.phase, SyncPhase.localOnly);
    expect(
      await store.getAllRecords(LocalNotesStore.namespaceForUser('u1')),
      isEmpty,
    );

    final guestNotes =
        await store.getVisibleNotes(LocalNotesStore.guestNamespace);
    expect(guestNotes.length, 1);
    expect(guestNotes.single.title, 'Pending Airplane Note');
    expect(guestNotes.single.userId, Note.guestUserId);
  });
}
