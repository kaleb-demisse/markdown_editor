import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:notes/firebase_options.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/notes_service.dart';

class FlutterFireAuthService implements AuthService {
  final StreamController<AuthUser?> _authController =
      StreamController<AuthUser?>.broadcast();
  StreamSubscription<User?>? _authSub;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  Future<void> initialize() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    _authSub?.cancel();
    _authSub = _auth.authStateChanges().listen((user) {
      _authController.add(_mapUser(user));
    });
    _authController.add(currentUser);
  }

  @override
  AuthUser? get currentUser => _mapUser(_auth.currentUser);

  @override
  Stream<AuthUser?> get authStateChanges => _authController.stream;

  AuthUser? _mapUser(User? user) {
    if (user == null) return null;
    return AuthUser(uid: user.uid, email: user.email);
  }

  @override
  Future<AuthUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user ?? _auth.currentUser;
      if (user == null) {
        throw const AppAuthException('unknown', 'Sign in returned no user.');
      }
      final authUser = AuthUser(uid: user.uid, email: user.email);
      _authController.add(authUser);
      return authUser;
    } on FirebaseAuthException catch (e) {
      throw AppAuthException(e.code, _friendlyError(e.code, e.message));
    }
  }

  @override
  Future<AuthUser> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user ?? _auth.currentUser;
      if (user == null) {
        throw const AppAuthException('unknown', 'Sign up returned no user.');
      }
      final authUser = AuthUser(uid: user.uid, email: user.email);
      _authController.add(authUser);
      return authUser;
    } on FirebaseAuthException catch (e) {
      throw AppAuthException(e.code, _friendlyError(e.code, e.message));
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw AppAuthException(e.code, _friendlyError(e.code, e.message));
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _authController.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppAuthException('no-user', 'No user is currently signed in.');
    }
    try {
      await user.delete();
      _authController.add(null);
    } on FirebaseAuthException catch (e) {
      throw AppAuthException(e.code, _friendlyError(e.code, e.message));
    }
  }

  static String _friendlyError(String code, String? fallback) {
    switch (code) {
      case 'user-not-found':
        return 'No account found for this email.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'email-already-in-use':
        return 'This email is already in use.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'requires-recent-login':
        return 'Recent login required. Please sign out and sign back in.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      default:
        return fallback ?? 'Authentication error ($code).';
    }
  }
}

class FlutterFireNotesService implements NotesService {
  CollectionReference<Map<String, dynamic>> get _notesRef =>
      FirebaseFirestore.instance.collection('notes');

  @override
  Stream<List<Note>> watchNotes(String userId) {
    return _notesRef.where('userId', isEqualTo: userId).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => Note.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<Note?> watchNote(String noteId) {
    return _notesRef.doc(noteId).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return Note.fromMap(doc.id, data);
    });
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
    final draft = Note(
      id: '',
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
    final docRef = await _notesRef.add(draft.toFirestoreMap());
    return draft.copyWith(id: docRef.id);
  }

  @override
  Future<void> updateNote(Note note) async {
    final now = DateTime.now();
    final updated = note.copyWith(
      date: Note.formatDate(now),
      updatedAt: now,
    );
    await _notesRef.doc(note.id).update({
      'title': updated.title,
      'content': updated.content,
      'date': updated.date,
      'color': updated.color,
      'updatedAt': updated.updatedAt.toUtc().toIso8601String(),
      'isPinned': updated.isPinned,
      'category': updated.category,
    });
  }

  @override
  Future<void> deleteNote(String noteId) => _notesRef.doc(noteId).delete();
}
