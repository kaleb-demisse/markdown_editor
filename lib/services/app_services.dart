import 'package:flutter/foundation.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/connectivity_monitor.dart';
import 'package:notes/services/flutterfire_backend.dart';
import 'package:notes/services/linux_firebase_rest_backend.dart';
import 'package:notes/services/local_notes_store.dart';
import 'package:notes/services/markdown_file_service.dart';
import 'package:notes/services/notes_service.dart';
import 'package:notes/services/remote_notes_data_source.dart';
import 'package:notes/services/syncing_notes_repository.dart';

/// Holds the active backend and local storage services for the current platform.
class AppServices {
  final AuthService auth;
  final NotesService notes;
  final LocalNotesStore? localStore;
  final ConnectivityMonitor? connectivity;
  final SyncingNotesRepository? syncRepository;
  final MarkdownFileService files;

  const AppServices({
    required this.auth,
    required this.notes,
    this.localStore,
    this.connectivity,
    this.syncRepository,
    this.files = const MarkdownFileService(),
  });

  String get activeWorkspaceUserId =>
      auth.currentUser?.uid ?? Note.guestUserId;

  bool get isGuestSession => auth.currentUser == null;

  ValueListenable<SyncState>? get syncState => syncRepository?.syncState;

  static bool get isLinuxDesktop =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  static Future<AppServices> initialize() async {
    final localStore = await LocalNotesStore.open();
    final connectivity = DeviceConnectivityMonitor();
    final AuthService auth;
    final RemoteNotesDataSource remote;

    if (isLinuxDesktop) {
      final linuxBackend = LinuxFirebaseRestBackend();
      await linuxBackend.initialize();
      auth = linuxBackend;
      remote = linuxBackend;
    } else {
      final flutterFireAuth = FlutterFireAuthService();
      await flutterFireAuth.initialize();
      auth = flutterFireAuth;
      remote = FlutterFireNotesService();
    }

    final syncRepository = SyncingNotesRepository(
      store: localStore,
      remote: remote,
      connectivity: connectivity,
      auth: auth,
    );

    return AppServices(
      auth: auth,
      notes: syncRepository,
      localStore: localStore,
      connectivity: connectivity,
      syncRepository: syncRepository,
    );
  }
}
