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
  AuthUser? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.services.auth.currentUser;
    _authSub = widget.services.auth.authStateChanges.listen((user) {
      if (!mounted) return;
      final previousUid = _currentUser?.uid;
      final nextUid = user?.uid;
      setState(() {
        _currentUser = user;
      });
      if (previousUid != nextUid) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.navigatorKey?.currentState?.popUntil((route) => route.isFirst);
        });
      }
    });
  }

  @override
  void dispose() {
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
