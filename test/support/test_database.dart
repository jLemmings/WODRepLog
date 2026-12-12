import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wodreplog/data/app_database.dart';

/// A fresh in-memory database with all migrations applied.
Future<Database> openTestDatabase() {
  sqfliteFfiInit();
  return openAppDatabase(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
  );
}
