import 'package:flutter/foundation.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/flutterfire_backend.dart';
import 'package:notes/services/linux_firebase_rest_backend.dart';
import 'package:notes/services/markdown_file_service.dart';
import 'package:notes/services/notes_service.dart';

/// Holds the active backend services for the current platform.
class AppServices {
  final AuthService auth;
  final NotesService notes;
  final MarkdownFileService files;

  const AppServices({
    required this.auth,
    required this.notes,
    this.files = const MarkdownFileService(),
  });

  static bool get isLinuxDesktop =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  static Future<AppServices> initialize() async {
    if (isLinuxDesktop) {
      final linuxBackend = LinuxFirebaseRestBackend();
      await linuxBackend.initialize();
      return AppServices(
        auth: linuxBackend,
        notes: linuxBackend,
      );
    }

    final auth = FlutterFireAuthService();
    await auth.initialize();
    final notes = FlutterFireNotesService();
    return AppServices(
      auth: auth,
      notes: notes,
    );
  }
}
