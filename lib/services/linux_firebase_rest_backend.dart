import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:notes/firebase_options.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/notes_service.dart';
import 'package:notes/services/remote_notes_data_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RestSession {
  final String uid;
  final String? email;
  final String idToken;
  final String refreshToken;
  final int expiresAtMs;

  const _RestSession({
    required this.uid,
    required this.email,
    required this.idToken,
    required this.refreshToken,
    required this.expiresAtMs,
  });

  bool get isExpiredOrExpiring =>
      DateTime.now().millisecondsSinceEpoch >= expiresAtMs - 120000;

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'email': email,
        'idToken': idToken,
        'refreshToken': refreshToken,
        'expiresAtMs': expiresAtMs,
      };

  factory _RestSession.fromJson(Map<String, dynamic> json) {
    return _RestSession(
      uid: json['uid'] as String,
      email: json['email'] as String?,
      idToken: json['idToken'] as String,
      refreshToken: json['refreshToken'] as String,
      expiresAtMs: json['expiresAtMs'] as int,
    );
  }
}

/// Pure-Dart Firebase Auth + Firestore REST implementation for Linux desktop,
/// using the exact same Firebase project and Firestore schema as FlutterFire.
class LinuxFirebaseRestBackend
    implements AuthService, NotesService, RemoteNotesDataSource {
  static const String _sessionPrefsKey = 'linux_firebase_session_v1';
  static const Duration _httpTimeout = Duration(seconds: 12);

  final http.Client _client;
  final StreamController<AuthUser?> _authController =
      StreamController<AuthUser?>.broadcast();
  final StreamController<List<Note>> _notesController =
      StreamController<List<Note>>.broadcast();

  _RestSession? _session;
  List<Note> _cachedNotes = const [];
  Timer? _pollTimer;
  int _notesListeners = 0;

  LinuxFirebaseRestBackend({http.Client? client})
      : _client = client ?? http.Client();

  String get _apiKey => DefaultFirebaseOptions.linux.apiKey;
  String get _projectId => DefaultFirebaseOptions.linux.projectId;

  @override
  AuthUser? get currentUser {
    final s = _session;
    if (s == null) return null;
    return AuthUser(uid: s.uid, email: s.email);
  }

  @override
  Stream<AuthUser?> get authStateChanges => _authController.stream;

  @override
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionPrefsKey);
    if (raw == null || raw.isEmpty) {
      _authController.add(null);
      return;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _session = _RestSession.fromJson(decoded);
    } catch (_) {
      await _clearSession();
      return;
    }

    if (_session!.isExpiredOrExpiring) {
      try {
        await _refreshIdToken();
      } on AppAuthException {
        // Explicit server rejection of refresh token already cleared session.
        return;
      } catch (_) {
        // Keep stored session when launching offline so local user_<uid>
        // cache remains accessible and sync resumes once back online.
      }
    }
    _authController.add(currentUser);
  }

  Future<void> _saveSession(_RestSession session) async {
    _session = session;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionPrefsKey, jsonEncode(session.toJson()));
    _authController.add(currentUser);
  }

  Future<void> _clearSession() async {
    _session = null;
    _cachedNotes = const [];
    _pollTimer?.cancel();
    _pollTimer = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionPrefsKey);
    _authController.add(null);
    _notesController.add(const []);
  }

  Future<String> _requireFreshToken() async {
    final session = _session;
    if (session == null) {
      throw const AppAuthException('no-user', 'Please sign in first.');
    }
    if (session.isExpiredOrExpiring) {
      await _refreshIdToken();
    }
    return _session!.idToken;
  }

  Future<void> _refreshIdToken() async {
    final session = _session;
    if (session == null) return;

    final uri = Uri.https(
      'securetoken.googleapis.com',
      '/v1/token',
      {'key': _apiKey},
    );
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'refresh_token',
        'refresh_token': session.refreshToken,
      },
    ).timeout(_httpTimeout);

    if (response.statusCode != 200) {
      if (response.statusCode >= 400 && response.statusCode < 500) {
        await _clearSession();
        throw const AppAuthException(
          'session-expired',
          'Session expired. Please sign in again.',
        );
      }
      throw RemoteSyncException(
        'Token refresh failed (${response.statusCode}).',
        isTransientNetwork: true,
      );
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;

    final expiresIn = int.tryParse('${body['expires_in'] ?? 3600}') ?? 3600;
    await _saveSession(
      _RestSession(
        uid: (body['user_id'] as String?) ?? session.uid,
        email: session.email,
        idToken: body['id_token'] as String,
        refreshToken:
            (body['refresh_token'] as String?) ?? session.refreshToken,
        expiresAtMs: DateTime.now().millisecondsSinceEpoch + expiresIn * 1000,
      ),
    );
  }

  @override
  Future<AuthUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final uri = Uri.https(
      'identitytoolkit.googleapis.com',
      '/v1/accounts:signInWithPassword',
      {'key': _apiKey},
    );
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'returnSecureToken': true,
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw _mapRestAuthError(data);
    }

    final expiresIn = int.tryParse('${data['expiresIn'] ?? 3600}') ?? 3600;
    final session = _RestSession(
      uid: data['localId'] as String,
      email: data['email'] as String?,
      idToken: data['idToken'] as String,
      refreshToken: data['refreshToken'] as String,
      expiresAtMs: DateTime.now().millisecondsSinceEpoch + expiresIn * 1000,
    );
    await _saveSession(session);
    return AuthUser(uid: session.uid, email: session.email);
  }

  @override
  Future<AuthUser> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final uri = Uri.https(
      'identitytoolkit.googleapis.com',
      '/v1/accounts:signUp',
      {'key': _apiKey},
    );
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'returnSecureToken': true,
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw _mapRestAuthError(data);
    }

    final expiresIn = int.tryParse('${data['expiresIn'] ?? 3600}') ?? 3600;
    final session = _RestSession(
      uid: data['localId'] as String,
      email: data['email'] as String?,
      idToken: data['idToken'] as String,
      refreshToken: data['refreshToken'] as String,
      expiresAtMs: DateTime.now().millisecondsSinceEpoch + expiresIn * 1000,
    );
    await _saveSession(session);
    return AuthUser(uid: session.uid, email: session.email);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    final uri = Uri.https(
      'identitytoolkit.googleapis.com',
      '/v1/accounts:sendOobCode',
      {'key': _apiKey},
    );
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'requestType': 'PASSWORD_RESET',
        'email': email,
      }),
    );

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw _mapRestAuthError(data);
    }
  }

  @override
  Future<void> signOut() => _clearSession();

  @override
  Future<void> deleteAccount() async {
    final token = await _requireFreshToken();
    final uri = Uri.https(
      'identitytoolkit.googleapis.com',
      '/v1/accounts:delete',
      {'key': _apiKey},
    );
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'idToken': token}),
    );

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw _mapRestAuthError(data);
    }
    await _clearSession();
  }

  AppAuthException _mapRestAuthError(Map<String, dynamic> body) {
    final err = body['error'];
    final rawMsg = (err is Map<String, dynamic> ? err['message'] : null)
            ?.toString() ??
        'UNKNOWN';
    final code = rawMsg.split(':').first.trim();

    switch (code) {
      case 'EMAIL_NOT_FOUND':
        return const AppAuthException(
            'user-not-found', 'No account found for this email.');
      case 'INVALID_PASSWORD':
      case 'INVALID_LOGIN_CREDENTIALS':
        return const AppAuthException(
            'wrong-password', 'Incorrect email or password.');
      case 'INVALID_EMAIL':
        return const AppAuthException(
            'invalid-email', 'Please enter a valid email address.');
      case 'EMAIL_EXISTS':
        return const AppAuthException(
            'email-already-in-use', 'This email is already in use.');
      case 'WEAK_PASSWORD':
        return const AppAuthException(
            'weak-password', 'Password should be at least 6 characters.');
      case 'CREDENTIAL_TOO_OLD_LOGIN_AGAIN':
        return const AppAuthException('requires-recent-login',
            'Recent login required. Please sign out and sign back in.');
      case 'TOO_MANY_ATTEMPTS_TRY_LATER':
        return const AppAuthException('too-many-requests',
            'Too many attempts. Please try again later.');
      default:
        return AppAuthException(code.toLowerCase(), rawMsg);
    }
  }

  // --- NotesService & RemoteNotesDataSource (Firestore REST) ---

  @override
  Stream<List<Note>> watchRemoteNotes(String userId) async* {
    _notesListeners++;
    _ensurePolling(userId);
    unawaited(_fetchNotesSilently(userId));

    try {
      await for (final list in _notesController.stream) {
        if (_session?.uid == userId) {
          yield list;
        }
      }
    } finally {
      _notesListeners--;
      if (_notesListeners <= 0) {
        _notesListeners = 0;
        _pollTimer?.cancel();
        _pollTimer = null;
      }
    }
  }

  @override
  Stream<List<Note>> watchNotes(String userId) async* {
    _notesListeners++;
    _ensurePolling(userId);

    // Trigger an immediate refresh and emit cached snapshot first.
    if (_cachedNotes.isNotEmpty) {
      yield _cachedNotes;
    } else {
      await _fetchNotesSilently(userId);
      yield _cachedNotes;
    }

    try {
      await for (final list in _notesController.stream) {
        yield list;
      }
    } finally {
      _notesListeners--;
      if (_notesListeners <= 0) {
        _notesListeners = 0;
        _pollTimer?.cancel();
        _pollTimer = null;
      }
    }
  }

  @override
  Stream<Note?> watchNote(String noteId) {
    final user = currentUser;
    if (user == null) return Stream.value(null);
    return watchNotes(user.uid).map((notes) {
      for (final note in notes) {
        if (note.id == noteId) return note;
      }
      return null;
    });
  }

  void _ensurePolling(String userId) {
    _pollTimer ??= Timer.periodic(
      const Duration(seconds: 20),
      (_) => _fetchNotesSilently(userId),
    );
  }

  Future<void> _fetchNotesSilently(String userId) async {
    try {
      await fetchNotes(userId);
    } catch (_) {
      // Retain cached list on transient offline error.
    }
  }

  @override
  Future<List<Note>> fetchNotes(String userId) async {
    final token = await _requireFreshToken();
    final uri = Uri.https(
      'firestore.googleapis.com',
      '/v1/projects/$_projectId/databases/(default)/documents:runQuery',
    );
    final response = await _client.post(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'structuredQuery': {
          'from': [
            {'collectionId': 'notes'}
          ],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'userId'},
              'op': 'EQUAL',
              'value': {'stringValue': userId},
            }
          },
        }
      }),
    ).timeout(_httpTimeout);

    if (response.statusCode != 200) {
      throw RemoteSyncException(
        'Failed to fetch remote notes (${response.statusCode}).',
        isTransientNetwork: response.statusCode >= 500,
      );
    }

    final rows = jsonDecode(response.body) as List<dynamic>;
    final List<Note> loaded = [];
    for (final row in rows) {
      if (row is Map<String, dynamic> && row['document'] != null) {
        loaded.add(
          Note.fromFirestoreRest(row['document'] as Map<String, dynamic>),
        );
      }
    }
    _cachedNotes = loaded;
    if (!_notesController.isClosed) {
      _notesController.add(_cachedNotes);
    }
    return loaded;
  }

  @override
  Future<void> upsertRemoteNote(Note note) async {
    final token = await _requireFreshToken();
    final uri = Uri.https(
      'firestore.googleapis.com',
      '/v1/projects/$_projectId/databases/(default)/documents/notes/${note.id}',
    );
    final response = await _client.patch(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'fields': note.toFirestoreRestFields()}),
    ).timeout(_httpTimeout);

    if (response.statusCode != 200) {
      throw RemoteSyncException(
        'Failed to upsert note (${response.statusCode}): ${response.body}',
        isTransientNetwork: response.statusCode >= 500,
      );
    }

    final saved = Note.fromFirestoreRest(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
    final index = _cachedNotes.indexWhere((n) => n.id == saved.id);
    if (index >= 0) {
      _cachedNotes = [
        for (var i = 0; i < _cachedNotes.length; i++)
          i == index ? saved : _cachedNotes[i],
      ];
    } else {
      _cachedNotes = [saved, ..._cachedNotes];
    }
    if (!_notesController.isClosed) {
      _notesController.add(_cachedNotes);
    }
  }

  @override
  Future<void> deleteRemoteNote(String noteId) async {
    final token = await _requireFreshToken();
    final uri = Uri.https(
      'firestore.googleapis.com',
      '/v1/projects/$_projectId/databases/(default)/documents/notes/$noteId',
    );
    final response = await _client.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(_httpTimeout);

    if (response.statusCode != 200 && response.statusCode != 404) {
      throw RemoteSyncException(
        'Failed to delete note (${response.statusCode}): ${response.body}',
        isTransientNetwork: response.statusCode >= 500,
      );
    }

    _cachedNotes = _cachedNotes.where((n) => n.id != noteId).toList();
    if (!_notesController.isClosed) {
      _notesController.add(_cachedNotes);
    }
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
    await upsertRemoteNote(note);
    return note;
  }

  @override
  Future<void> updateNote(Note note) async {
    final now = DateTime.now();
    final updated = note.copyWith(
      date: Note.formatDate(now),
      updatedAt: now,
    );
    await upsertRemoteNote(updated);
  }

  @override
  Future<void> deleteNote(String noteId) => deleteRemoteNote(noteId);
}
