import 'package:material_ui/material_ui.dart';
import 'package:notes/screens/home_screen.dart';
import 'package:notes/screens/log_in.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.initialize();
  runApp(MyApp(services: services));
}

class MyApp extends StatelessWidget {
  final AppServices services;

  const MyApp({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Markdown Editor',
      debugShowCheckedModeBanner: false,
      home: StreamBuilder<AuthUser?>(
        stream: services.auth.authStateChanges,
        initialData: services.auth.currentUser,
        builder: (context, snapshot) {
          final user = snapshot.data;
          if (user == null) {
            return Login(services: services);
          }
          return HomeScreen(services: services);
        },
      ),
    );
  }
}
