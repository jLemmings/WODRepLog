import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../data/csv_codec.dart';
import '../data/repositories.dart';

class ImportSummary {
  const ImportSummary({
    required this.lifts,
    required this.workouts,
    required this.skipped,
    this.qualifiers = 0,
  });

  final int lifts;
  final int workouts;
  final int qualifiers;
  final int skipped;
}

/// CSV backup: export shares three files, import reads one picked file.
class DataTransferService {
  const DataTransferService({
    required this.lifts,
    required this.workouts,
    required this.qualifiers,
    required this.exportDirectory,
  });

  final LiftRepository lifts;
  final WorkoutRepository workouts;
  final QualifierRepository qualifiers;
  final Future<Directory> Function() exportDirectory;

  Future<List<File>> writeExportFiles() async {
    final directory = await exportDirectory();
    await directory.create(recursive: true);
    final date = DateTime.now().toIso8601String().substring(0, 10);
    final liftFile = File(p.join(directory.path, 'wodreplog_lifts_$date.csv'));
    final workoutFile = File(
      p.join(directory.path, 'wodreplog_workouts_$date.csv'),
    );
    final qualifierFile = File(
      p.join(directory.path, 'wodreplog_qualifiers_$date.csv'),
    );
    await liftFile.writeAsString(encodeLiftsCsv(await lifts.all()));
    await workoutFile.writeAsString(
      encodeWorkoutsCsv(await workouts.results()),
    );
    await qualifierFile.writeAsString(
      encodeQualifiersCsv(await qualifiers.all()),
    );
    return [liftFile, workoutFile, qualifierFile];
  }

  Future<void> shareExport() async {
    final files = await writeExportFiles();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final file in files) XFile(file.path, mimeType: 'text/csv'),
        ],
      ),
    );
  }

  /// Returns null when the user cancels the picker.
  Future<ImportSummary?> pickAndImport() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    if (picked.isEmpty) return null;
    final content = await picked.first.xFile.readAsString();
    return importCsv(content);
  }

  Future<ImportSummary> importCsv(String content) async {
    final parsed = parseExportCsv(content);
    if (parsed.lifts.isNotEmpty) await lifts.saveAll(parsed.lifts);
    if (parsed.workouts.isNotEmpty) await workouts.saveResults(parsed.workouts);
    if (parsed.qualifiers.isNotEmpty) {
      await qualifiers.saveAll(parsed.qualifiers);
    }
    return ImportSummary(
      lifts: parsed.lifts.length,
      workouts: parsed.workouts.length,
      qualifiers: parsed.qualifiers.length,
      skipped: parsed.skippedRows,
    );
  }
}
