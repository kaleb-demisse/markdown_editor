import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notes/screens/home_screen.dart';
import 'package:notes/screens/log_in.dart';
import 'package:notes/screens/sign_up.dart';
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
          home: AuthGate(
            services: widget.services,
            themeController: widget.themeController,
            navigatorKey: _navigatorKey,
          ),
        );
      },
    );
  }
}

/// Keeps auth-state routing mounted at the root route so switching between
/// Sign In and Sign Up never replaces or unmounts the auth listener.
class AuthGate extends StatefulWidget {
  final AppServices services;
  final ThemeController themeController;
  final GlobalKey<NavigatorState>? navigatorKey;

  const AuthGate({
    super.key,
    required this.services,
    required this.themeController,
    this.navigatorKey,
  });

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthUser?>? _authSub;
  AuthUser? _currentUser;
  bool _showSignUp = false;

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
        if (user == null && previousUid != null) {
          _showSignUp = false;
        }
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
    final user = _currentUser;
    if (user != null) {
      return HomeScreen(
        key: ValueKey('home_${user.uid}'),
        services: widget.services,
        themeController: widget.themeController,
      );
    }

    if (_showSignUp) {
      return SignUp(
        services: widget.services,
        themeController: widget.themeController,
        onSwitchToSignIn: () => setState(() => _showSignUp = false),
      );
    }

    return Login(
      services: widget.services,
      themeController: widget.themeController,
      onSwitchToSignUp: () => setState(() => _showSignUp = true),
    );
  }
}
