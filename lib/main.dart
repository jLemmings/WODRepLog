import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'app_scope.dart';
import 'data/app_database.dart';
import 'data/repositories.dart';
import 'data/settings_controller.dart';
import 'services/data_transfer_service.dart';
import 'services/platform_services.dart';
import 'services/recording_processor.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final database = await openAppDatabase(
    factory: databaseFactory,
    path: p.join(await getDatabasesPath(), 'wodreplog.db'),
  );
  final lifts = LiftRepository(database);
  final workouts = WorkoutRepository(database);
  final qualifiers = QualifierRepository(database);
  await importLegacyLiftEntries(preferences: preferences, lifts: lifts);

  final cameras = await const CameraService().availableDeviceCameras();

  Future<Directory> appDirectory(String name) async =>
      Directory(p.join((await getApplicationDocumentsDirectory()).path, name));

  runApp(
    WodRepLogApp(
      dependencies: AppDependencies(
        settings: SettingsController(preferences),
        lifts: lifts,
        workouts: workouts,
        qualifiers: qualifiers,
        cameras: cameras,
        recordingProcessor: RecordingProcessor(
          recordingsDirectory: () => appDirectory('recordings'),
          // Shared videos live in the cache: Android's file provider serves
          // it to YouTube, and the system may clear it when space runs low.
          sharedDirectory: () async => Directory(
            p.join((await getTemporaryDirectory()).path, 'shared_videos'),
          ),
        ),
        dataTransfer: DataTransferService(
          lifts: lifts,
          workouts: workouts,
          qualifiers: qualifiers,
          exportDirectory: () async =>
              Directory(p.join((await getTemporaryDirectory()).path, 'export')),
        ),
      ),
    ),
  );
}
