import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/main.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/home_screen.dart';
import 'package:notes/screens/log_in.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/connectivity_monitor.dart';
import 'package:notes/services/local_notes_store.dart';
import 'package:notes/services/notes_service.dart';
import 'package:notes/services/remote_notes_data_source.dart';
import 'package:notes/services/syncing_notes_repository.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/theme_controller.dart';
import 'package:notes/widgets/markdown_editor_view.dart';
import 'package:notes/widgets/note_card.dart';
import 'package:notes/widgets/note_color_picker.dart';

class _FakeAuthService implements AuthService {
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  _FakeAuthService({
    AuthUser? initialUser = const AuthUser(
      uid: 'u1',
      email: 'writer@example.com',
    ),
  }) : _user = initialUser;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  AuthUser? get currentUser => _user;

  @override
  Future<void> initialize() async {
    _controller.add(_user);
  }

  @override
  Future<AuthUser> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _user = AuthUser(uid: 'u1', email: email);
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<void> deleteAccount() async {
    _user = null;
    _controller.add(null);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<AuthUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _user = AuthUser(uid: 'u1', email: email);
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }
}

class _FakeNotesService implements NotesService, RemoteNotesDataSource {
  final StreamController<List<Note>> _controller =
      StreamController<List<Note>>.broadcast();
  bool failRemoteCalls = false;
  final List<Note> _items = [
    Note(
      id: 'n1',
      userId: 'u1',
      title: 'Pinned Architecture',
      content: '# Overview\n\nClean monochrome writing flow.',
      date: '2026-12-18',
      color: Note.defaultColorIndex,
      createdAt: DateTime(2026, 12, 18),
      updatedAt: DateTime(2026, 12, 18),
      isPinned: true,
      category: 'Work',
    ),
    Note(
      id: 'n2',
      userId: 'u1',
      title: 'Reading List',
      content: '- Designing Data-Intensive Applications\n- Typography Manual',
      date: '2026-12-17',
      color: 2,
      createdAt: DateTime(2026, 12, 17),
      updatedAt: DateTime(2026, 12, 17),
      isPinned: false,
      category: 'Personal',
    ),
  ];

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
    final created = Note(
      id: 'n_${_items.length + 1}',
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
    _items.insert(0, created);
    _controller.add(List.unmodifiable(_items));
    return created;
  }

  @override
  Future<void> deleteNote(String noteId) async {
    _items.removeWhere((n) => n.id == noteId);
    _controller.add(List.unmodifiable(_items));
  }

  @override
  Future<void> updateNote(Note note) async {
    final idx = _items.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      _items[idx] = note;
      _controller.add(List.unmodifiable(_items));
    }
  }

  @override
  Stream<Note?> watchNote(String noteId) {
    return watchNotes('u1').map((list) {
      for (final item in list) {
        if (item.id == noteId) return item;
      }
      return null;
    });
  }

  @override
  Stream<List<Note>> watchNotes(String userId) async* {
    yield List.unmodifiable(_items);
    yield* _controller.stream;
  }

  @override
  Future<List<Note>> fetchNotes(String userId) async {
    if (failRemoteCalls) {
      throw const RemoteSyncException('Simulated offline failure');
    }
    return List.unmodifiable(_items.where((n) => n.userId == userId));
  }

  @override
  Stream<List<Note>> watchRemoteNotes(String userId) {
    return _controller.stream
        .map((list) => list.where((n) => n.userId == userId).toList());
  }

  @override
  Future<void> upsertRemoteNote(Note note) async {
    if (failRemoteCalls) {
      throw const RemoteSyncException('Simulated offline failure');
    }
    final idx = _items.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      _items[idx] = note;
    } else {
      _items.insert(0, note);
    }
    _controller.add(List.unmodifiable(_items));
  }

  @override
  Future<void> deleteRemoteNote(String noteId) async {
    if (failRemoteCalls) {
      throw const RemoteSyncException('Simulated offline failure');
    }
    _items.removeWhere((n) => n.id == noteId);
    _controller.add(List.unmodifiable(_items));
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Note model parses legacy color, REST format, and counts', () {
    final note = Note.fromMap('abc', {
      'userId': 'u1',
      'title': 'Sample',
      'content': '# Hello\n\nThis is **Markdown** text.',
      'date': '2026-12-18',
      'color': -1,
    });

    expect(note.color, Note.defaultColorIndex);
    expect(note.wordCount, 6);
    expect(note.plainTextExcerpt, 'Hello This is Markdown text.');

    final restNote = Note.fromFirestoreRest({
      'name': 'projects/notes-6d281/databases/(default)/documents/notes/doc99',
      'fields': {
        'userId': {'stringValue': 'u1'},
        'title': {'stringValue': 'From REST'},
        'content': {'stringValue': 'Body text'},
        'date': {'stringValue': '2026-12-18'},
        'color': {'integerValue': '4'},
        'isPinned': {'booleanValue': true},
        'category': {'stringValue': 'Linux'},
      },
    });
    expect(restNote.id, 'doc99');
    expect(restNote.color, 4);
    expect(restNote.isPinned, true);
    expect(restNote.category, 'Linux');
  });

  test('Dark mode tokens are strictly achromatic grayscale (no blue tint)', () {
    const dark = MonochromeTokens.dark;
    for (final color in [
      dark.canvas,
      dark.surface,
      dark.elevatedSurface,
      dark.border,
      dark.strongBorder,
      dark.textPrimary,
      dark.textSecondary,
      dark.textMuted,
      dark.accent,
      dark.onAccent,
      dark.codeBackground,
    ]) {
      final r = (color.r * 255).round();
      final g = (color.g * 255).round();
      final b = (color.b * 255).round();
      expect(r, g, reason: 'Expected neutral gray without green/red bias');
      expect(g, b, reason: 'Expected neutral gray without blue-black bias');
    }
  });

  test('NotePalette defaults to pure white in light mode and charcoal in dark',
      () {
    final lightDefault = NotePalette.resolve(null, Brightness.light);
    final darkDefault = NotePalette.resolve(null, Brightness.dark);

    expect(lightDefault.background, const Color(0xFFFFFFFF));
    expect(darkDefault.background, const Color(0xFF141414));
    expect(
      NotePalette.resolve(999, Brightness.light).background,
      const Color(0xFFFFFFFF),
    );
  });

  testWidgets('NoteCard renders cleanly without Chip pills', (tester) async {
    final note = Note(
      id: '1',
      userId: 'u1',
      title: 'Meeting Notes',
      content: 'Discussed monochrome redesign.',
      date: '2026-12-18',
      color: Note.defaultColorIndex,
      createdAt: DateTime(2026, 12, 18),
      updatedAt: DateTime(2026, 12, 18),
      category: 'Work',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            height: 220,
            child: NoteCard(note: note, onTap: () {}),
          ),
        ),
      ),
    );

    expect(find.text('Meeting Notes'), findsOneWidget);
    expect(find.text('Discussed monochrome redesign.'), findsOneWidget);
    expect(find.text('3w'), findsOneWidget);
    expect(find.byType(Chip), findsNothing);
  });

  testWidgets('NoteColorPicker updates selected color on tap', (tester) async {
    int selected = Note.defaultColorIndex;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: NoteColorPicker(
                selectedColor: selected,
                onColorSelected: (c) => setState(() => selected = c),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.byTooltip('Warm Sand'));
    await tester.pump();
    expect(selected, 2);
  });

  testWidgets('MarkdownNoteEditor defaults to white, tracks counts, and saves',
      (tester) async {
    NoteDraftResult? saved;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MarkdownNoteEditor(
          screenTitle: 'New Note',
          dateLabel: '2026-12-18',
          onSave: (draft) async {
            saved = draft;
            return true;
          },
        ),
      ),
    );

    await tester.enterText(find.bySemanticsLabel('Note Title').first, 'My Note');
    await tester.enterText(
      find.widgetWithText(TextField, 'Start writing in Markdown...'),
      'One two three four',
    );
    await tester.pump();

    expect(find.textContaining('4 words'), findsOneWidget);

    await tester.tap(find.text('Preview'));
    await tester.pump();
    expect(find.text('One two three four'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.title, 'My Note');
    expect(saved!.color, Note.defaultColorIndex);
  });

  testWidgets(
      'HomeScreen keeps theme switcher only in Settings and filters notes',
      (tester) async {
    final services = AppServices(
      auth: _FakeAuthService(),
      notes: _FakeNotesService(),
    );
    final themeController = ThemeController(initialMode: ThemeMode.light);

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeController.themeMode,
            home: HomeScreen(
              services: services,
              themeController: themeController,
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Pinned Architecture'), findsOneWidget);
    expect(find.text('Reading List'), findsOneWidget);

    // No theme toggle button on HomeScreen AppBar.
    expect(find.byTooltip('Switch to Dark Mode'), findsNothing);
    expect(find.byTooltip('Switch to Light Mode'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'Search notes...'),
      'Typography',
    );
    await tester.pump();

    expect(find.text('Reading List'), findsOneWidget);
    expect(find.text('Pinned Architecture'), findsNothing);

    // Theme switching lives inside Settings via Light / Auto / Dark circular options.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Always light'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(themeController.themeMode, ThemeMode.dark);
    expect(find.text('Always dark'), findsOneWidget);

    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    expect(themeController.themeMode, ThemeMode.system);
    expect(find.text('Matches system appearance'), findsOneWidget);
  });

  testWidgets('Login shows validation message when fields are empty',
      (tester) async {
    final services = AppServices(
      auth: _FakeAuthService(),
      notes: _FakeNotesService(),
    );
    final themeController = ThemeController(initialMode: ThemeMode.light);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Login(
          services: services,
          themeController: themeController,
        ),
      ),
    );

    expect(find.byTooltip('Switch to Dark Mode'), findsNothing);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pump();
    expect(find.text('Please enter your email address.'), findsOneWidget);
  });

  testWidgets(
      'MyApp starts in Guest Workspace without sign-in, then transitions on Sign Up, Log Out, and Sign In',
      (tester) async {
    final store = await LocalNotesStore.openInMemory(dbName: 'guest_flow.db');
    final auth = _FakeAuthService(initialUser: null);
    final remote = _FakeNotesService();
    final connectivity = InMemoryConnectivityMonitor(initialOnline: true);
    final syncRepo = SyncingNotesRepository(
      store: store,
      remote: remote,
      connectivity: connectivity,
      auth: auth,
      periodicSyncInterval: Duration.zero,
    );
    addTearDown(() async {
      syncRepo.dispose();
      connectivity.dispose();
      await store.close();
    });

    final services = AppServices(
      auth: auth,
      localStore: store,
      connectivity: connectivity,
      syncRepository: syncRepo,
      notes: syncRepo,
    );
    final themeController = ThemeController(initialMode: ThemeMode.light);

    await tester.pumpWidget(
      MyApp(services: services, themeController: themeController),
    );
    await tester.pumpAndSettle();

    // Launches straight into HomeScreen (guest mode) without a login wall.
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('No notes yet'), findsOneWidget);

    // Create a local guest note while signed out.
    await tester.tap(find.byTooltip('New Note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Note Title').first, 'Guest Draft');
    await tester.enterText(
      find.widgetWithText(TextField, 'Start writing in Markdown...'),
      'Saved locally offline',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Guest Draft'), findsOneWidget);

    // Open Settings while signed out -> shows Local Workspace & Sign in action.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Local Workspace'), findsOneWidget);
    expect(find.text('Sign in or create account'), findsOneWidget);
    expect(find.text('Log out'), findsNothing);

    await tester.tap(find.text('Sign in or create account'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Sign Up'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'you@example.com'),
      'newuser@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Create password'),
      'secret123',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Confirm password'),
      'secret123',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign Up'));
    await tester.pumpAndSettle();

    // Prompted to merge Guest Draft -> choose Keep Separate to verify isolation.
    expect(find.text('Merge Local Notes?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Keep Separate'));
    await tester.pumpAndSettle();

    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Pinned Architecture'), findsOneWidget);

    // Open Settings -> shows Sync status ("All changes synced") and Log Out.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('newuser@example.com'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(find.text('All changes synced'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Log Out'));
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Guest Draft'), findsOneWidget);

    // Sign in again -> choose Merge Notes into existing account.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in or create account'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'you@example.com'),
      'newuser@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Enter password'),
      'secret123',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Merge Local Notes?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Merge Notes'));
    await tester.pumpAndSettle();

    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Pinned Architecture'), findsOneWidget);
    expect(find.text('Guest Draft'), findsOneWidget);
  });

  testWidgets('Phone viewport renders Home, Settings, and Editor without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final services = AppServices(
      auth: _FakeAuthService(),
      notes: _FakeNotesService(),
    );
    final themeController = ThemeController(initialMode: ThemeMode.dark);

    await tester.pumpWidget(
      MyApp(services: services, themeController: themeController),
    );
    await tester.pumpAndSettle();

    // Verify 2-column grid fits both cards side-by-side on mobile.
    final firstRect = tester.getRect(find.text('Pinned Architecture'));
    final secondRect = tester.getRect(find.text('Reading List'));
    expect(firstRect.width, lessThan(200));
    expect(secondRect.width, lessThan(200));

    // Open New Note editor on narrow mobile AppBar without overflow.
    await tester.tap(find.byTooltip('New Note'));
    await tester.pumpAndSettle();
    expect(find.text('Write'), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);

    // Pop back and open Settings + NoteReader on 390px phone viewport.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pinned Architecture'));
    await tester.pumpAndSettle();
    expect(find.text('Pinned Architecture'), findsOneWidget);
  });

  testWidgets(
      'Offline edits warn on Sign Out and preserve a local copy when requested',
      (tester) async {
    final store = await LocalNotesStore.openInMemory(dbName: 'offline_out.db');
    final auth = _FakeAuthService(
      initialUser: const AuthUser(uid: 'u1', email: 'writer@example.com'),
    );
    final remote = _FakeNotesService();
    final connectivity = InMemoryConnectivityMonitor(initialOnline: false);
    final syncRepo = SyncingNotesRepository(
      store: store,
      remote: remote,
      connectivity: connectivity,
      auth: auth,
      periodicSyncInterval: Duration.zero,
    );
    addTearDown(() async {
      syncRepo.dispose();
      connectivity.dispose();
      await store.close();
    });

    final services = AppServices(
      auth: auth,
      localStore: store,
      connectivity: connectivity,
      syncRepository: syncRepo,
      notes: syncRepo,
    );
    final themeController = ThemeController(initialMode: ThemeMode.light);

    await tester.pumpWidget(
      MyApp(services: services, themeController: themeController),
    );
    await tester.pumpAndSettle();

    // Create a note while signed in and offline.
    await tester.tap(find.byTooltip('New Note'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.bySemanticsLabel('Note Title').first,
      'Unsynced Airplane Note',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Start writing in Markdown...'),
      'Written offline before logging out.',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Unsynced Airplane Note'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Offline — 1 pending change'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Unsynced Changes'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Save Local Copy'));
    await tester.pumpAndSettle();

    // Returned to guest workspace with preserved local copy.
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Unsynced Airplane Note'), findsOneWidget);
    expect(auth.currentUser, isNull);
  });
}
