import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

Future<Database> openPlatformNotesDatabase(String dbName) async {
  final dir = await getApplicationDocumentsDirectory();
  final storageDir = Directory(p.join(dir.path, 'markdown_editor'));
  if (!await storageDir.exists()) {
    await storageDir.create(recursive: true);
  }
  final dbPath = p.join(storageDir.path, dbName);
  return databaseFactoryIo.openDatabase(dbPath);
}
