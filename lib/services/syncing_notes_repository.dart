import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/connectivity_monitor.dart';
import 'package:notes/services/local_notes_store.dart';
import 'package:notes/services/notes_service.dart';
import 'package:notes/services/remote_notes_data_source.dart';

/// Current synchronization lifecycle phase for the active workspace.
enum SyncPhase {
  localOnly,
  idle,
  syncing,
  offline,
  error,
}

/// Snapshot of offline-outbox & cloud synchronization status exposed to UI.
class SyncState {
  final SyncPhase phase;
  final bool isOnline;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  const SyncState({
    this.phase = SyncPhase.localOnly,
    this.isOnline = true,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });

  bool get isSyncing => phase == SyncPhase.syncing;

  SyncState copyWith({
    SyncPhase? phase,
    bool? isOnline,
    int? pendingCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearLastError = false,
  }) {
    return SyncState(
      phase: phase ?? this.phase,
      isOnline: isOnline ?? this.isOnline,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }

  /// Plain-text summary string for compact display in Settings (no pills/dots).
  String get summaryLabel {
    switch (phase) {
      case SyncPhase.localOnly:
        return 'Stored locally on this device';
      case SyncPhase.syncing:
        return pendingCount > 0
            ? 'Syncing $pendingCount pending ${pendingCount == 1 ? 'change' : 'changes'}...'
            : 'Syncing...';
      case SyncPhase.offline:
        if (pendingCount > 0) {
          return 'Offline — $pendingCount pending ${pendingCount == 1 ? 'change' : 'changes'}';
        }
        return 'Offline';
      case SyncPhase.error:
        if (pendingCount > 0) {
          return 'Sync paused — $pendingCount pending ${pendingCount == 1 ? 'change' : 'changes'}';
        }
        return 'Sync issue — tap to retry';
      case SyncPhase.idle:
        if (pendingCount > 0) {
          return '$pendingCount pending ${pendingCount == 1 ? 'change' : 'changes'}';
        }
        return 'All changes synced';
    }
  }
}

/// Summary returned before signing out so the UI can warn about unpushed edits.
class SignOutPreparation {
  final int pendingCount;
  final bool requiresDecision;

  const SignOutPreparation({
    required this.pendingCount,
    required this.requiresDecision,
  });
}

/// Result summary of merging guest notes into a signed-in account.
class GuestMergeResult {
  final int mergedCount;
  final int skippedDuplicateCount;
  final int renamedCount;

  const GuestMergeResult({
    required this.mergedCount,
    required this.skippedDuplicateCount,
    required this.renamedCount,
  });
}

/// Output of [NoteMergeHelper.planMerge] ready for durable local commit.
class MergePlan {
  final List<LocalNoteRecord> recordsToCommit;
  final int mergedCount;
  final int skippedDuplicateCount;
  final int renamedCount;

  const MergePlan({
    required this.recordsToCommit,
    required this.mergedCount,
    required this.skippedDuplicateCount,
    required this.renamedCount,
  });
}

/// Pure helper computing safe, non-destructive note merges with exact-match
/// deduplication and `"(Local)"` title collision resolution.
class NoteMergeHelper {
  const NoteMergeHelper._();

  static String _signature(Note note) =>
      '${note.title.trim()}\u0000${note.content.trim()}';

  static String _resolveNonCollidingTitle(
    String rawTitle,
    Set<String> occupiedTitles,
  ) {
    final trimmed = rawTitle.trim();
    if (!occupiedTitles.contains(trimmed)) {
      return rawTitle;
    }

    final base = trimmed.isEmpty ? 'Untitled' : trimmed;
    final firstCandidate = '$base (Local)';
    if (!occupiedTitles.contains(firstCandidate)) {
      return firstCandidate;
    }

    var suffix = 2;
    while (occupiedTitles.contains('$base (Local $suffix)')) {
      suffix++;
    }
    return '$base (Local $suffix)';
  }

  /// Plans promotion of [sourceNotes] into [targetUserId] against
  /// [existingTargetNotes]. Exact `(title.trim(), content.trim())` matches are
  /// skipped; same-title/different-content collisions are renamed cleanly.
  static MergePlan planMerge({
    required List<Note> sourceNotes,
    required List<Note> existingTargetNotes,
    required String targetUserId,
    required DateTime now,
    SyncStatus promotedSyncStatus = SyncStatus.pendingCreate,
  }) {
    final existingSignatures = <String>{
      for (final note in existingTargetNotes) _signature(note),
    };
    final occupiedTitles = <String>{
      for (final note in existingTargetNotes) note.title.trim(),
    };

    final records = <LocalNoteRecord>[];
    var skipped = 0;
    var renamed = 0;

    for (final source in sourceNotes) {
      final sig = _signature(source);
      if (existingSignatures.contains(sig)) {
        skipped++;
        continue;
      }

      final resolvedTitle =
          _resolveNonCollidingTitle(source.title, occupiedTitles);
      if (resolvedTitle != source.title) {
        renamed++;
      }

      final promotedNote = source.copyWith(
        id: NoteIdGenerator.generate(),
        userId: targetUserId,
        title: resolvedTitle,
        date: Note.formatDate(now),
        updatedAt: now,
      );

      existingSignatures.add(_signature(promotedNote));
      occupiedTitles.add(promotedNote.title.trim());

      records.add(
        LocalNoteRecord(
          note: promotedNote,
          syncStatus: promotedSyncStatus,
        ),
      );
    }

    return MergePlan(
      recordsToCommit: records,
      mergedCount: records.length,
      skippedDuplicateCount: skipped,
      renamedCount: renamed,
    );
  }
}

/// Unified local-first [NotesService] with durable Sembast storage, an offline
/// mutation outbox (`pendingCreate`/`pendingUpdate`/`pendingDelete`), Last-Write-
/// Wins reconciliation with dirty-flag protection, guest-to-account merge, and
/// safe sign-out handling.
class SyncingNotesRepository implements NotesService {
  final LocalNotesStore _store;
  final RemoteNotesDataSource _remote;
  final ConnectivityMonitor _connectivity;
  final AuthService _auth;
  final Duration _periodicSyncInterval;

  final ValueNotifier<SyncState> syncState = ValueNotifier(const SyncState());

  StreamSubscription<bool>? _connectivitySub;
  StreamSubscription<List<Note>>? _remoteWatchSub;
  Timer? _periodicTimer;

  String? _activeUserId;
  bool _hasConfiguredInitialUser = false;
  Future<dynamic>? _syncMutex;
  bool _isPushPullInProgress = false;
  bool _resyncRequested = false;
  bool _disposed = false;

  factory SyncingNotesRepository({
    required LocalNotesStore store,
    required RemoteNotesDataSource remote,
    required ConnectivityMonitor connectivity,
    required AuthService auth,
    Duration periodicSyncInterval = const Duration(seconds: 45),
  }) {
    return SyncingNotesRepository._internal(
      store,
      remote,
      connectivity,
      auth,
      periodicSyncInterval,
    );
  }

  SyncingNotesRepository._internal(
    this._store,
    this._remote,
    this._connectivity,
    this._auth,
    this._periodicSyncInterval,
  ) {
    _connectivitySub = _connectivity.onConnectivityChanged.listen((online) {
      if (_disposed) return;
      _handleConnectivityChange(online);
    });
    unawaited(setActiveUser(_auth.currentUser?.uid));
  }

  static String? _normalizeUid(String? userId) {
    if (userId == null || userId.isEmpty || userId == Note.guestUserId) {
      return null;
    }
    return userId;
  }

  String? get activeUserId => _activeUserId ?? _normalizeUid(_auth.currentUser?.uid);

  String get activeNamespace => LocalNotesStore.namespaceForUser(activeUserId);

  Future<void> _handleConnectivityChange(bool online) async {
    if (_disposed) return;
    final uid = _activeUserId;
    if (uid == null) {
      syncState.value = syncState.value.copyWith(
        phase: SyncPhase.localOnly,
        isOnline: online,
        pendingCount: 0,
        clearLastError: true,
      );
      return;
    }

    syncState.value = syncState.value.copyWith(
      isOnline: online,
      phase: online
          ? (_isPushPullInProgress ? SyncPhase.syncing : SyncPhase.idle)
          : SyncPhase.offline,
      clearLastError: online,
    );

    final pending =
        await _store.countPendingSync(LocalNotesStore.namespaceForUser(uid));
    if (_disposed || _activeUserId != uid) return;

    if (!online) {
      syncState.value = syncState.value.copyWith(
        phase: SyncPhase.offline,
        isOnline: false,
        pendingCount: pending,
      );
      return;
    }

    syncState.value = syncState.value.copyWith(
      isOnline: true,
      pendingCount: pending,
      phase: _isPushPullInProgress ? SyncPhase.syncing : SyncPhase.idle,
      clearLastError: true,
    );
    unawaited(syncNow());
  }

  /// Switches the active synchronization workspace when auth state changes.
  Future<void> setActiveUser(String? uid) async {
    if (_disposed) return;
    final normalized = _normalizeUid(uid);
    if (_hasConfiguredInitialUser && _activeUserId == normalized) {
      return;
    }
    _hasConfiguredInitialUser = true;
    _activeUserId = normalized;

    await _remoteWatchSub?.cancel();
    _remoteWatchSub = null;
    _periodicTimer?.cancel();
    _periodicTimer = null;

    final online = await _connectivity.isOnline;
    if (_disposed || _activeUserId != normalized) return;

    if (normalized == null) {
      syncState.value = SyncState(
        phase: SyncPhase.localOnly,
        isOnline: online,
        pendingCount: 0,
      );
      return;
    }

    final ns = LocalNotesStore.namespaceForUser(normalized);
    final pending = await _store.countPendingSync(ns);
    if (_disposed || _activeUserId != normalized) return;

    syncState.value = SyncState(
      phase: online ? SyncPhase.idle : SyncPhase.offline,
      isOnline: online,
      pendingCount: pending,
      lastSyncedAt: syncState.value.lastSyncedAt,
    );

    _remoteWatchSub = _remote.watchRemoteNotes(normalized).listen(
      (snapshot) {
        if (_disposed || _activeUserId != normalized || _isPushPullInProgress) {
          return;
        }
        unawaited(_enqueueSerialized(() async {
          if (_disposed || _activeUserId != normalized) return;
          await _reconcileRemoteSnapshot(normalized, snapshot);
          await _refreshPendingCount(normalized);
        }));
      },
      onError: (_) {
        // Real-time stream errors fall back silently to explicit outbox syncs.
      },
    );

    if (_periodicSyncInterval > Duration.zero) {
      _periodicTimer = Timer.periodic(_periodicSyncInterval, (_) {
        if (!_disposed && _activeUserId == normalized) {
          unawaited(syncNow());
        }
      });
    }

    unawaited(syncNow());
  }

  /// Triggers an immediate sync check when the host app returns to foreground.
  void onAppResumed() {
    if (_disposed) return;
    if (_activeUserId != null) {
      unawaited(syncNow());
    }
  }

  // --- NotesService (Local-First + Optimistic Outbox) ---

  @override
  Stream<List<Note>> watchNotes(String userId) {
    final ns = LocalNotesStore.namespaceForUser(userId);
    return _store.watchVisibleNotes(ns);
  }

  @override
  Stream<Note?> watchNote(String noteId) {
    return _store.watchVisibleNote(activeNamespace, noteId);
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
    final normalizedUid = _normalizeUid(userId);
    final isGuest = normalizedUid == null;
    final note = Note(
      id: NoteIdGenerator.generate(),
      userId: isGuest ? Note.guestUserId : normalizedUid,
      title: title,
      content: content,
      date: Note.formatDate(now),
      color: color,
      createdAt: now,
      updatedAt: now,
      isPinned: isPinned,
      category: category,
    );

    final ns = LocalNotesStore.namespaceForUser(normalizedUid);
    await _store.upsertRecord(
      ns,
      LocalNoteRecord(
        note: note,
        syncStatus: isGuest ? SyncStatus.localOnly : SyncStatus.pendingCreate,
      ),
    );

    if (!isGuest) {
      await _refreshPendingCount(normalizedUid);
      unawaited(syncNow());
    }
    return note;
  }

  @override
  Future<void> updateNote(Note note) async {
    final now = DateTime.now();
    final updated = note.copyWith(
      date: Note.formatDate(now),
      updatedAt: now,
    );
    final normalizedUid = _normalizeUid(note.userId);
    final isGuest = normalizedUid == null;
    final ns = LocalNotesStore.namespaceForUser(normalizedUid);
    final existing = await _store.getRecord(ns, note.id);

    final SyncStatus nextStatus;
    if (isGuest) {
      nextStatus = SyncStatus.localOnly;
    } else if (existing?.syncStatus == SyncStatus.pendingCreate) {
      nextStatus = SyncStatus.pendingCreate;
    } else {
      nextStatus = SyncStatus.pendingUpdate;
    }

    await _store.upsertRecord(
      ns,
      LocalNoteRecord(
        note: updated,
        syncStatus: nextStatus,
        lastSyncedAt: existing?.lastSyncedAt,
      ),
    );

    if (!isGuest) {
      await _refreshPendingCount(normalizedUid);
      unawaited(syncNow());
    }
  }

  @override
  Future<void> deleteNote(String noteId) async {
    final normalizedUid = activeUserId;
    if (normalizedUid == null) {
      await _store.deleteRecordPermanently(
        LocalNotesStore.guestNamespace,
        noteId,
      );
      return;
    }

    final ns = LocalNotesStore.namespaceForUser(normalizedUid);
    final existing = await _store.getRecord(ns, noteId);
    if (existing == null) return;

    // Never synced to cloud yet -> delete permanently right away.
    if (existing.syncStatus == SyncStatus.pendingCreate ||
        existing.syncStatus == SyncStatus.localOnly) {
      await _store.deleteRecordPermanently(ns, noteId);
      await _refreshPendingCount(normalizedUid);
      return;
    }

    await _store.upsertRecord(
      ns,
      existing.copyWith(
        note: existing.note.copyWith(updatedAt: DateTime.now()),
        syncStatus: SyncStatus.pendingDelete,
        isDeleted: true,
      ),
    );
    await _refreshPendingCount(normalizedUid);
    unawaited(syncNow());
  }

  // --- Outbox Synchronization Engine ---

  Future<T> _enqueueSerialized<T>(Future<T> Function() task) {
    final previous = _syncMutex ?? Future<void>.value();
    final completer = Completer<T>();
    _syncMutex = completer.future;

    () async {
      try {
        try {
          await previous;
        } catch (_) {}
        final result = await task();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      } finally {
        if (identical(_syncMutex, completer.future)) {
          _syncMutex = null;
        }
      }
    }();

    return completer.future;
  }

  /// Pushes all queued local mutations (`pendingCreate` -> `pendingUpdate` ->
  /// `pendingDelete`) and pulls remote updates with dirty-flag protection.
  Future<void> syncNow() {
    if (_disposed) return Future<void>.value();
    if (_isPushPullInProgress && _syncMutex != null) {
      _resyncRequested = true;
      return _syncMutex!.then((_) {});
    }

    return _enqueueSerialized<void>(() async {
      do {
        _resyncRequested = false;
        final uid = _activeUserId;
        if (uid == null || _disposed) return;

        _isPushPullInProgress = true;
        try {
          await _executePushPullPass(uid);
        } finally {
          _isPushPullInProgress = false;
        }
      } while (_resyncRequested && !_disposed && _activeUserId != null);
    });
  }

  Future<void> _executePushPullPass(String uid) async {
    final ns = LocalNotesStore.namespaceForUser(uid);
    final online = await _connectivity.isOnline;
    if (!online) {
      final pending = await _store.countPendingSync(ns);
      if (!_disposed && _activeUserId == uid) {
        syncState.value = syncState.value.copyWith(
          phase: SyncPhase.offline,
          isOnline: false,
          pendingCount: pending,
        );
      }
      return;
    }

    final initialPending = await _store.countPendingSync(ns);
    if (!_disposed && _activeUserId == uid) {
      syncState.value = syncState.value.copyWith(
        phase: SyncPhase.syncing,
        isOnline: true,
        pendingCount: initialPending,
        clearLastError: true,
      );
    }

    try {
      // Phase A: Push local outbox sequentially.
      final records = await _store.getAllRecords(ns);
      final creates = records
          .where((r) => !r.isDeleted && r.syncStatus == SyncStatus.pendingCreate)
          .toList()
        ..sort((a, b) => a.note.createdAt.compareTo(b.note.createdAt));

      final updates = records
          .where((r) => !r.isDeleted && r.syncStatus == SyncStatus.pendingUpdate)
          .toList()
        ..sort((a, b) => a.note.updatedAt.compareTo(b.note.updatedAt));

      final deletes = records
          .where((r) => r.isDeleted || r.syncStatus == SyncStatus.pendingDelete)
          .toList()
        ..sort((a, b) => a.note.updatedAt.compareTo(b.note.updatedAt));

      for (final record in [...creates, ...updates]) {
        if (_disposed || _activeUserId != uid) return;
        await _remote.upsertRemoteNote(record.note);

        // Re-read before clearing dirty flag so concurrent typing during
        // upload is preserved for the next outbox pass.
        final latest = await _store.getRecord(ns, record.note.id);
        if (latest != null &&
            !latest.isDeleted &&
            latest.syncStatus == record.syncStatus &&
            latest.note.updatedAt.toUtc().millisecondsSinceEpoch ==
                record.note.updatedAt.toUtc().millisecondsSinceEpoch) {
          await _store.upsertRecord(
            ns,
            latest.copyWith(
              syncStatus: SyncStatus.synced,
              lastSyncedAt: DateTime.now(),
              isDeleted: false,
            ),
          );
        }
      }

      for (final record in deletes) {
        if (_disposed || _activeUserId != uid) return;
        await _remote.deleteRemoteNote(record.note.id);

        final latest = await _store.getRecord(ns, record.note.id);
        if (latest == null ||
            (latest.isDeleted && latest.syncStatus == SyncStatus.pendingDelete)) {
          await _store.deleteRecordPermanently(ns, record.note.id);
        }
      }

      // Phase B: Pull authoritative server state with dirty-flag protection.
      if (_disposed || _activeUserId != uid) return;
      final remoteNotes = await _remote.fetchNotes(uid);
      if (_disposed || _activeUserId != uid) return;

      await _reconcileRemoteSnapshot(uid, remoteNotes);

      final remaining = await _store.countPendingSync(ns);
      if (!_disposed && _activeUserId == uid) {
        syncState.value = SyncState(
          phase: SyncPhase.idle,
          isOnline: true,
          pendingCount: remaining,
          lastSyncedAt: DateTime.now(),
        );
      }
    } catch (e) {
      final onlineNow = await _connectivity.isOnline;
      final remaining = await _store.countPendingSync(ns);
      if (!_disposed && _activeUserId == uid) {
        syncState.value = syncState.value.copyWith(
          phase: onlineNow ? SyncPhase.error : SyncPhase.offline,
          isOnline: onlineNow,
          pendingCount: remaining,
          lastError: e.toString(),
        );
      }
    }
  }

  Future<void> _reconcileRemoteSnapshot(
    String uid,
    List<Note> remoteNotes,
  ) async {
    final ns = LocalNotesStore.namespaceForUser(uid);
    final localRecords = await _store.getAllRecords(ns);
    final localById = <String, LocalNoteRecord>{
      for (final record in localRecords) record.note.id: record,
    };

    final remoteIds = <String>{};
    final toUpsert = <LocalNoteRecord>[];
    final now = DateTime.now();

    for (final remoteNote in remoteNotes) {
      remoteIds.add(remoteNote.id);
      final local = localById[remoteNote.id];

      if (local == null) {
        toUpsert.add(
          LocalNoteRecord(
            note: remoteNote,
            syncStatus: SyncStatus.synced,
            lastSyncedAt: now,
          ),
        );
        continue;
      }

      // Dirty-flag protection: never overwrite unpushed local edits/deletes.
      if (local.isPendingSync || local.isDeleted) {
        continue;
      }

      final remoteMs = remoteNote.updatedAt.toUtc().millisecondsSinceEpoch;
      final localMs = local.note.updatedAt.toUtc().millisecondsSinceEpoch;
      if (remoteMs >= localMs &&
          (_notesDiffer(local.note, remoteNote) ||
              local.syncStatus != SyncStatus.synced)) {
        toUpsert.add(
          LocalNoteRecord(
            note: remoteNote,
            syncStatus: SyncStatus.synced,
            lastSyncedAt: now,
          ),
        );
      }
    }

    if (toUpsert.isNotEmpty) {
      await _store.upsertAll(ns, toUpsert);
    }

    for (final local in localRecords) {
      if (!remoteIds.contains(local.note.id) && !local.isPendingSync) {
        await _store.deleteRecordPermanently(ns, local.note.id);
      }
    }
  }

  bool _notesDiffer(Note a, Note b) {
    return a.userId != b.userId ||
        a.title != b.title ||
        a.content != b.content ||
        a.date != b.date ||
        a.color != b.color ||
        a.isPinned != b.isPinned ||
        a.category != b.category ||
        a.createdAt.toUtc().millisecondsSinceEpoch !=
            b.createdAt.toUtc().millisecondsSinceEpoch ||
        a.updatedAt.toUtc().millisecondsSinceEpoch !=
            b.updatedAt.toUtc().millisecondsSinceEpoch;
  }

  Future<void> _refreshPendingCount(String uid) async {
    if (_disposed || _activeUserId != uid) return;
    final pending =
        await _store.countPendingSync(LocalNotesStore.namespaceForUser(uid));
    if (_disposed || _activeUserId != uid) return;
    syncState.value = syncState.value.copyWith(pendingCount: pending);
  }

  // --- Guest -> Account Merge & Safe Sign-Out ---

  /// Counts visible notes currently stored in the unsigned-in guest workspace.
  Future<int> countGuestNotes() {
    return _store.countVisibleNotes(LocalNotesStore.guestNamespace);
  }

  /// Merges all guest notes into [uid]'s account workspace using exact-match
  /// deduplication and `"(Local)"` title suffixing on collisions. Clears the
  /// guest workspace ONLY after durable local commit into `user_<uid>`.
  Future<GuestMergeResult> mergeGuestNotesInto(String uid) {
    return _enqueueSerialized(() async {
      final result = await _mergeGuestNotesLocked(uid);
      return result;
    });
  }

  Future<GuestMergeResult> _mergeGuestNotesLocked(String uid) async {
    final guestNotes =
        await _store.getVisibleNotes(LocalNotesStore.guestNamespace);
    if (guestNotes.isEmpty) {
      return const GuestMergeResult(
        mergedCount: 0,
        skippedDuplicateCount: 0,
        renamedCount: 0,
      );
    }

    final userNs = LocalNotesStore.namespaceForUser(uid);
    if (await _connectivity.isOnline) {
      try {
        final remoteNotes = await _remote.fetchNotes(uid);
        await _reconcileRemoteSnapshot(uid, remoteNotes);
      } catch (_) {
        // Proceed using locally cached account notes when offline.
      }
    }

    final accountNotes = await _store.getVisibleNotes(userNs);
    final plan = NoteMergeHelper.planMerge(
      sourceNotes: guestNotes,
      existingTargetNotes: accountNotes,
      targetUserId: uid,
      now: DateTime.now(),
      promotedSyncStatus: SyncStatus.pendingCreate,
    );

    if (plan.recordsToCommit.isNotEmpty) {
      await _store.upsertAll(userNs, plan.recordsToCommit);
    }
    await _store.clearNamespace(LocalNotesStore.guestNamespace);

    if (_activeUserId == uid) {
      await _refreshPendingCount(uid);
      unawaited(syncNow());
    }

    return GuestMergeResult(
      mergedCount: plan.mergedCount,
      skippedDuplicateCount: plan.skippedDuplicateCount,
      renamedCount: plan.renamedCount,
    );
  }

  /// Attempts an outbox flush and reports whether unpushed edits remain
  /// before signing out.
  Future<SignOutPreparation> prepareSignOut() async {
    final uid = activeUserId;
    if (uid == null) {
      return const SignOutPreparation(
        pendingCount: 0,
        requiresDecision: false,
      );
    }

    final userNs = LocalNotesStore.namespaceForUser(uid);
    var pending = await _store.countPendingSync(userNs);
    if (pending > 0 && await _connectivity.isOnline) {
      await syncNow();
      pending = await _store.countPendingSync(userNs);
    }

    return SignOutPreparation(
      pendingCount: pending,
      requiresDecision: pending > 0,
    );
  }

  /// Finalizes sign-out: optionally saves unpushed notes back to `guest`,
  /// wipes the cached `user_<uid>` workspace, signs out of Firebase Auth, and
  /// switches cleanly back to the local workspace.
  Future<void> completeSignOut({bool copyUnsyncedToGuest = false}) async {
    final uid = activeUserId;
    await _enqueueSerialized(() async {
      if (uid != null) {
        final userNs = LocalNotesStore.namespaceForUser(uid);
        if (copyUnsyncedToGuest) {
          final records = await _store.getAllRecords(userNs);
          final unsyncedVisible = records
              .where(
                (r) =>
                    !r.isDeleted &&
                    (r.syncStatus == SyncStatus.pendingCreate ||
                        r.syncStatus == SyncStatus.pendingUpdate),
              )
              .map((r) => r.note)
              .toList();

          if (unsyncedVisible.isNotEmpty) {
            final existingGuestNotes =
                await _store.getVisibleNotes(LocalNotesStore.guestNamespace);
            final plan = NoteMergeHelper.planMerge(
              sourceNotes: unsyncedVisible,
              existingTargetNotes: existingGuestNotes,
              targetUserId: Note.guestUserId,
              now: DateTime.now(),
              promotedSyncStatus: SyncStatus.localOnly,
            );
            if (plan.recordsToCommit.isNotEmpty) {
              await _store.upsertAll(
                LocalNotesStore.guestNamespace,
                plan.recordsToCommit,
              );
            }
          }
        }
        await _store.clearNamespace(userNs);
      }

      await _auth.signOut();
    });

    await setActiveUser(null);
  }

  /// Clears cached local records for [uid] (for example after account deletion).
  Future<void> clearAccountWorkspace(String uid) async {
    final normalized = _normalizeUid(uid);
    if (normalized == null) return;
    await _store.clearNamespace(LocalNotesStore.namespaceForUser(normalized));
  }

  void dispose() {
    _disposed = true;
    _connectivitySub?.cancel();
    _remoteWatchSub?.cancel();
    _periodicTimer?.cancel();
    syncState.dispose();
  }
}
