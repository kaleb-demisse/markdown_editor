import 'package:material_ui/material_ui.dart';
import 'package:notes/screens/home_screen.dart';
import 'package:notes/screens/log_in.dart';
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

class MyApp extends StatelessWidget {
  final AppServices services;
  final ThemeController themeController;

  const MyApp({
    super.key,
    required this.services,
    required this.themeController,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Markdown Editor',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeController.themeMode,
          home: StreamBuilder<AuthUser?>(
            stream: services.auth.authStateChanges,
            initialData: services.auth.currentUser,
            builder: (context, snapshot) {
              final user = snapshot.data;
              if (user == null) {
                return Login(
                  services: services,
                  themeController: themeController,
                );
              }
              return HomeScreen(
                services: services,
                themeController: themeController,
              );
            },
          ),
        );
      },
    );
  }
}
