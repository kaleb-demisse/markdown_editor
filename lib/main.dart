import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/home_screen.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.initialize();
  final themeController = await ThemeController.load();
  runApp(MyApp(services: services, themeController: themeController));
}

class MyApp extends StatefulWidget {
  final AppServices services;
  final ThemeController themeController;

  const MyApp({
    super.key,
    required this.services,
    required this.themeController,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.themeController,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'Markdown Editor',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: widget.themeController.themeMode,
          home: WorkspaceGate(
            services: widget.services,
            themeController: widget.themeController,
            navigatorKey: _navigatorKey,
          ),
        );
      },
    );
  }
}

/// Root workspace host allowing immediate offline guest usage and seamless
/// transitions when signing in or out later.
class WorkspaceGate extends StatefulWidget {
  final AppServices services;
  final ThemeController themeController;
  final GlobalKey<NavigatorState>? navigatorKey;

  const WorkspaceGate({
    super.key,
    required this.services,
    required this.themeController,
    this.navigatorKey,
  });

  @override
  State<WorkspaceGate> createState() => _WorkspaceGateState();
}

class _WorkspaceGateState extends State<WorkspaceGate> {
  StreamSubscription<AuthUser?>? _authSub;
  AppLifecycleListener? _lifecycleListener;
  AuthUser? _currentUser;
  bool _isHandlingGuestMergePrompt = false;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.services.auth.currentUser;
    unawaited(widget.services.syncRepository?.setActiveUser(_currentUser?.uid));

    _lifecycleListener = AppLifecycleListener(
      onResume: () => widget.services.syncRepository?.onAppResumed(),
    );

    _authSub = widget.services.auth.authStateChanges.listen((user) {
      if (!mounted) return;
      final previousUid = _currentUser?.uid;
      final nextUid = user?.uid;

      setState(() {
        _currentUser = user;
      });
      unawaited(widget.services.syncRepository?.setActiveUser(nextUid));

      if (previousUid != nextUid) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          widget.navigatorKey?.currentState?.popUntil((route) => route.isFirst);
          if (previousUid == null && nextUid != null) {
            unawaited(_maybePromptGuestMerge(user!));
          }
        });
      }
    });
  }

  Future<void> _maybePromptGuestMerge(AuthUser signedInUser) async {
    final syncRepo = widget.services.syncRepository;
    if (syncRepo == null || _isHandlingGuestMergePrompt) return;

    _isHandlingGuestMergePrompt = true;
    try {
      final guestCount = await syncRepo.countGuestNotes();
      if (guestCount <= 0 || !mounted) return;

      final dialogContext = widget.navigatorKey?.currentContext ?? context;
      if (!dialogContext.mounted) return;

      final tokens = MonochromeTokens.of(dialogContext);
      final accountLabel = signedInUser.email ?? 'your account';

      final shouldMerge = await showDialog<bool>(
        context: dialogContext,
        barrierDismissible: false,
        builder: (ctx) {
          return AlertDialog(
            title: const Text(
              'Merge Local Notes?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            content: Text(
              'You have $guestCount local ${guestCount == 1 ? 'note' : 'notes'} on this device. Merge ${guestCount == 1 ? 'it' : 'them'} into $accountLabel?\n\nExact duplicates are skipped automatically, and matching titles are kept as "(Local)" copies.',
              style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
            ),
            actionsPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(
                  'Keep Separate',
                  style: TextStyle(color: tokens.textMuted),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.accent,
                  foregroundColor: tokens.onAccent,
                  minimumSize: const Size(0, 36),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Merge Notes'),
              ),
            ],
          );
        },
      );

      if (shouldMerge != true || !mounted) return;
      final result = await syncRepo.mergeGuestNotesInto(signedInUser.uid);
      if (!mounted) return;

      final messenger =
          ScaffoldMessenger.maybeOf(widget.navigatorKey?.currentContext ?? context);
      if (messenger != null) {
        final details = <String>[
          if (result.mergedCount > 0)
            'Merged ${result.mergedCount} ${result.mergedCount == 1 ? 'note' : 'notes'}',
          if (result.skippedDuplicateCount > 0)
            '${result.skippedDuplicateCount} duplicate skipped',
          if (result.renamedCount > 0) '${result.renamedCount} renamed',
        ];
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              details.isEmpty
                  ? 'All local notes already exist in your account.'
                  : '${details.join(', ')}.',
            ),
          ),
        );
      }
    } finally {
      _isHandlingGuestMergePrompt = false;
    }
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final workspaceId = _currentUser?.uid ?? Note.guestUserId;

    return HomeScreen(
      key: ValueKey('home_$workspaceId'),
      services: widget.services,
      themeController: widget.themeController,
    );
  }
}
