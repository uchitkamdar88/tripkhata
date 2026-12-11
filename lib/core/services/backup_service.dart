import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/repositories/trip_repository.dart';
import '../../domain/backup/backup_models.dart';

class BackupService {
  const BackupService._();

  static const String appVersion = '1.0.0+1';

  static String _backupFileName() {
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    return 'tripkhata_backup_$stamp.json';
  }

  static Future<Uint8List> createBackupBytes(TripRepository repo) async {
    final payload = await repo.exportBackup(appVersion: appVersion);
    final jsonString =
        const JsonEncoder.withIndent('  ').convert(BackupSerializer.toJsonMap(payload));
    return Uint8List.fromList(utf8.encode(jsonString));
  }

  static Future<void> shareBackup(TripRepository repo) async {
    final bytes = await createBackupBytes(repo);
    final fileName = _backupFileName();
    final tempDir = await getTemporaryDirectory();
    final file = File(p.join(tempDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        text: 'TripKhata offline JSON backup',
      ),
    );
    await repo.recordLastBackup(DateTime.now().toUtc());
  }

  static Future<Uri?> saveBackupToFile(TripRepository repo) async {
    final bytes = await createBackupBytes(repo);
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Save TripKhata JSON Backup',
      fileName: _backupFileName(),
      bytes: bytes,
    );
    if (savedUri != null) {
      await repo.recordLastBackup(DateTime.now().toUtc());
    }
    return savedUri;
  }

  static Future<BackupPayload?> pickAndParseBackup() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Select TripKhata backup (.json)',
      type: FileType.any,
    );
    if (file == null) return null;

    Uint8List? bytes;
    if (file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    } else {
      bytes = await file.readAsBytes();
    }

    return parseBackupBytes(bytes);
  }

  static BackupPayload parseBackupBytes(Uint8List bytes) {
    try {
      final text = utf8.decode(bytes);
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, Object?>) {
        throw const BackupException(
          'Invalid backup file: expected a JSON object.',
        );
      }
      return BackupSerializer.fromJsonMap(decoded);
    } on BackupException {
      rethrow;
    } on FormatException {
      throw const BackupException(
        'Selected file is not valid JSON or is corrupted.',
      );
    } catch (e) {
      throw BackupException('Could not parse backup file: $e');
    }
  }
}
