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
import 'package:notes/services/notes_service.dart';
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

class _FakeNotesService implements NotesService {
  final StreamController<List<Note>> _controller =
      StreamController<List<Note>>.broadcast();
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
    expect(darkDefault.background, const Color(0xFF121212));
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
    expect(find.text('3 words'), findsOneWidget);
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

  testWidgets('HomeScreen shows pinned notes, filters by search, and toggles theme',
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

    await tester.enterText(
      find.widgetWithText(TextField, 'Search notes...'),
      'Typography',
    );
    await tester.pump();

    expect(find.text('Reading List'), findsOneWidget);
    expect(find.text('Pinned Architecture'), findsNothing);

    await tester.tap(find.byTooltip('Switch to Dark Mode'));
    await tester.pumpAndSettle();
    expect(themeController.themeMode, ThemeMode.dark);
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

    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pump();
    expect(find.text('Please enter your email address.'), findsOneWidget);
  });

  testWidgets(
      'MyApp AuthGate transitions to HomeScreen after Sign Up, Log Out, and Sign In',
      (tester) async {
    final services = AppServices(
      auth: _FakeAuthService(initialUser: null),
      notes: _FakeNotesService(),
    );
    final themeController = ThemeController(initialMode: ThemeMode.light);

    await tester.pumpWidget(
      MyApp(services: services, themeController: themeController),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);

    // Switch to Sign Up, switch back to Sign In, then back to Sign Up.
    await tester.tap(find.widgetWithText(TextButton, 'Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Sign Up'));
    await tester.pumpAndSettle();

    // Complete Sign Up -> must immediately enter HomeScreen.
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'newuser@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'secret123',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Repeat Password'),
      'secret123',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign Up'));
    await tester.pumpAndSettle();

    expect(find.text('Markdown Editor'), findsOneWidget);
    expect(find.text('Pinned Architecture'), findsOneWidget);

    // Log out from Profile -> must return to Sign In.
    await tester.tap(find.byTooltip('Account & Appearance'));
    await tester.pumpAndSettle();
    expect(find.text('newuser@example.com'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Log Out'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);

    // Sign in -> must immediately enter HomeScreen again.
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'newuser@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'secret123',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Markdown Editor'), findsOneWidget);
    expect(find.text('Pinned Architecture'), findsOneWidget);
  });
}
