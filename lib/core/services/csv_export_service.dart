import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/backup/backup_models.dart';
import '../../domain/engine/inr_formatter.dart';
import '../../domain/models/trip_models.dart';
import '../utils/date_formatters.dart';

class CsvExportService {
  const CsvExportService._();

  static String buildTripCsv(TripBackupBundle bundle) {
    final memberMap = {for (final m in bundle.members) m.id: m};
    final buf = StringBuffer();
    // UTF-8 BOM so spreadsheets display ₹ and Gujarati/Hindi characters cleanly
    buf.write('\uFEFF');
    buf.writeln(
      'Date,Description,Category,Payment Mode,Amount (INR),Paid By,Split Type,Split Among,Note',
    );

    for (final day in bundle.trip.allDays) {
      final dayExpenses = bundle.expenses
          .where((e) => normalizeCalendarDate(e.date) == day)
          .toList();
      final dayStr = AppDateFormatters.fullDay(day);

      if (dayExpenses.isEmpty) {
        buf.writeln(
          '${_csvCell(dayStr)},${_csvCell('No shared expenses')},,,0,,,,',
        );
      } else {
        for (final exp in dayExpenses) {
          final paidBy = exp.payers
              .map((payer) =>
                  '${memberMap[payer.memberId]?.name ?? 'Member'}: ${InrFormatter.format(payer.amountPaise)}')
              .join(' | ');
          final splitAmong = exp.splits
              .map((s) =>
                  '${memberMap[s.memberId]?.name ?? 'Member'}: ${InrFormatter.format(s.amountPaise)}')
              .join(' | ');
          final rupeeVal = (exp.amountPaise / 100).toStringAsFixed(2);
          buf.writeln([
            _csvCell(dayStr),
            _csvCell(exp.description),
            _csvCell(exp.category.label),
            _csvCell(exp.paymentMode.label),
            _csvCell(rupeeVal),
            _csvCell(paidBy),
            _csvCell(exp.splitType.name),
            _csvCell(splitAmong),
            _csvCell(exp.note ?? ''),
          ].join(','));
        }
      }
    }

    return buf.toString();
  }

  static String _csvCell(String raw) {
    final escaped = raw.replaceAll('"', '""');
    return '"$escaped"';
  }

  static Future<void> shareCsv({
    required TripBackupBundle bundle,
  }) async {
    final csv = buildTripCsv(bundle);
    final bytes = utf8.encode(csv);
    final sanitized = bundle.trip.name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final fileName =
        '${sanitized.isEmpty ? 'tripkhata' : sanitized}_expenses.csv';

    final tempDir = await getTemporaryDirectory();
    final file = File(p.join(tempDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        text: 'TripKhata CSV export for ${bundle.trip.name}',
      ),
    );
  }

  static Future<Uri?> saveCsv({
    required TripBackupBundle bundle,
  }) async {
    final csv = buildTripCsv(bundle);
    final bytes = Uint8List.fromList(utf8.encode(csv));
    final sanitized = bundle.trip.name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final fileName =
        '${sanitized.isEmpty ? 'tripkhata' : sanitized}_expenses.csv';

    return FilePicker.saveFile(
      dialogTitle: 'Save TripKhata CSV',
      fileName: fileName,
      bytes: bytes,
    );
  }
}
