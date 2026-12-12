import 'package:sqflite/sqflite.dart';

/// Schema migrations, keyed by the version they upgrade *to*. To change the
/// schema, add the next version here; never edit an existing migration.
final Map<int, Future<void> Function(DatabaseExecutor db)> _migrations = {
  1: (db) async {
    await db.execute('''
      CREATE TABLE lift_entries (
        id TEXT PRIMARY KEY,
        lift_name TEXT NOT NULL,
        weight_kg REAL NOT NULL,
        reps INTEGER NOT NULL,
        performed_at TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_lift_entries_name ON lift_entries(lift_name)',
    );
    await db.execute('''
      CREATE TABLE workout_results (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        timer_type TEXT NOT NULL,
        config_json TEXT NOT NULL,
        performed_at TEXT NOT NULL,
        elapsed_seconds INTEGER NOT NULL,
        finish_seconds INTEGER,
        rounds INTEGER,
        reps INTEGER,
        notes TEXT NOT NULL DEFAULT '',
        video_saved INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE workout_presets (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        config_json TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  },
  2: (db) async {
    await db.execute('''
      CREATE TABLE qualifier_entries (
        id TEXT PRIMARY KEY,
        event TEXT NOT NULL,
        workout TEXT NOT NULL,
        division TEXT NOT NULL,
        score_type TEXT NOT NULL,
        time_seconds INTEGER,
        rounds INTEGER,
        reps INTEGER,
        load_kg REAL,
        tiebreak_seconds INTEGER,
        performed_at TEXT NOT NULL,
        submitted INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
  },
  3: (db) async {
    await db.execute(
      'ALTER TABLE qualifier_entries '
      'ADD COLUMN video_saved INTEGER NOT NULL DEFAULT 0',
    );
  },
};

int get databaseSchemaVersion =>
    _migrations.keys.reduce((a, b) => a > b ? a : b);

/// Opens the app database at [path] with [factory] (the platform factory in
/// the app, an in-memory FFI factory in tests).
Future<Database> openAppDatabase({
  required DatabaseFactory factory,
  required String path,
}) {
  return factory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: databaseSchemaVersion,
      onCreate: (db, version) => _migrate(db, 0, version),
      onUpgrade: _migrate,
    ),
  );
}

Future<void> _migrate(Database db, int from, int to) async {
  await db.transaction((txn) async {
    for (var version = from + 1; version <= to; version++) {
      final migration = _migrations[version];
      if (migration == null) {
        throw StateError('Missing database migration to version $version');
      }
      await migration(txn);
    }
  });
}
