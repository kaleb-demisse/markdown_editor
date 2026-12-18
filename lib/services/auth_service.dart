/// Lightweight authenticated user representation across FlutterFire and Linux REST.
class AuthUser {
  final String uid;
  final String? email;

  const AuthUser({
    required this.uid,
    this.email,
  });
}

/// Platform-independent authentication exception mapped from Firebase Auth or REST.
class AppAuthException implements Exception {
  final String code;
  final String message;

  const AppAuthException(this.code, this.message);

  @override
  String toString() => message;
}

/// Abstraction over Firebase Auth so Android, Web, Apple, Windows, and Linux
/// desktop share a single reactive authentication flow.
abstract class AuthService {
  AuthUser? get currentUser;

  Stream<AuthUser?> get authStateChanges;

  Future<void> initialize();

  Future<AuthUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  });

  Future<AuthUser> createUserWithEmailAndPassword({
    required String email,
    required String password,
  });

  Future<void> sendPasswordResetEmail(String email);

  Future<void> signOut();

  Future<void> deleteAccount();
}
