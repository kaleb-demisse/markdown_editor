import 'package:flutter/foundation.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/flutterfire_backend.dart';
import 'package:notes/services/linux_firebase_rest_backend.dart';
import 'package:notes/services/local_notes_service.dart';
import 'package:notes/services/local_notes_store.dart';
import 'package:notes/services/markdown_file_service.dart';
import 'package:notes/services/notes_service.dart';
import 'package:notes/services/workspace_notes_service.dart';

/// Holds the active backend and local storage services for the current platform.
class AppServices {
  final AuthService auth;
  final NotesService notes;
  final LocalNotesStore? localStore;
  final MarkdownFileService files;

  const AppServices({
    required this.auth,
    required this.notes,
    this.localStore,
    this.files = const MarkdownFileService(),
  });

  String get activeWorkspaceUserId =>
      auth.currentUser?.uid ?? Note.guestUserId;

  bool get isGuestSession => auth.currentUser == null;

  static bool get isLinuxDesktop =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  static Future<AppServices> initialize() async {
    final localStore = await LocalNotesStore.open();
    final localNotes = LocalNotesService(localStore);

    if (isLinuxDesktop) {
      final linuxBackend = LinuxFirebaseRestBackend();
      await linuxBackend.initialize();
      return AppServices(
        auth: linuxBackend,
        localStore: localStore,
        notes: WorkspaceNotesService(
          auth: linuxBackend,
          local: localNotes,
          remote: linuxBackend,
        ),
      );
    }

    final auth = FlutterFireAuthService();
    await auth.initialize();
    final remoteNotes = FlutterFireNotesService();
    return AppServices(
      auth: auth,
      localStore: localStore,
      notes: WorkspaceNotesService(
        auth: auth,
        local: localNotes,
        remote: remoteNotes,
      ),
    );
  }
}
