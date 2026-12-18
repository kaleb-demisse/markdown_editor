import 'package:sembast_web/sembast_web.dart';

Future<Database> openPlatformNotesDatabase(String dbName) {
  return databaseFactoryWeb.openDatabase(dbName);
}
