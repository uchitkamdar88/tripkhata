import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../domain/backup/backup_models.dart';
import '../../domain/engine/inr_formatter.dart';
import '../../domain/models/accounting_models.dart';
import '../../domain/models/trip_models.dart';
import '../utils/date_formatters.dart';

class PdfFontBundle {
  const PdfFontBundle({
    required this.regular,
    required this.bold,
    required this.fallbacks,
  });

  final pw.Font regular;
  final pw.Font bold;
  final List<pw.Font> fallbacks;

  static Future<PdfFontBundle> loadFromAssets() async {
    final regularData =
        await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    final gujaratiData =
        await rootBundle.load('assets/fonts/NotoSansGujarati-Regular.ttf');
    final devanagariData =
        await rootBundle.load('assets/fonts/NotoSansDevanagari-Regular.ttf');

    return PdfFontBundle(
      regular: pw.Font.ttf(regularData),
      bold: pw.Font.ttf(boldData),
      fallbacks: [
        pw.Font.ttf(gujaratiData),
        pw.Font.ttf(devanagariData),
      ],
    );
  }
}

class PdfExportService {
  const PdfExportService._();

  static const PdfColor _teal = PdfColor.fromInt(0xFF005C55);
  static const PdfColor _slateText = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _slateMuted = PdfColor.fromInt(0xFF475569);
  static const PdfColor _slateSurface = PdfColor.fromInt(0xFFF1F5F9);
  static const PdfColor _slateBorder = PdfColor.fromInt(0xFFCBD5E1);
  static const PdfColor _green = PdfColor.fromInt(0xFF15803D);
  static const PdfColor _red = PdfColor.fromInt(0xFFBA1A1A);

  /// Generates a multi-page offline PDF report for [bundle] and [summary].
  static Future<Uint8List> buildTripReportPdf({
    required TripBackupBundle bundle,
    required TripAccountingSummary summary,
    PdfFontBundle? fonts,
    DateTime? generatedAt,
  }) async {
    final fontBundle = fonts ?? await PdfFontBundle.loadFromAssets();
    final now = generatedAt ?? DateTime.now();
    final trip = bundle.trip;
    final memberMap = {for (final m in bundle.members) m.id: m};

    final doc = pw.Document(
      title: '${trip.name} — TripKhata Report',
      author: 'TripKhata',
      theme: pw.ThemeData.withFont(
        base: fontBundle.regular,
        bold: fontBundle.bold,
        fontFallback: fontBundle.fallbacks,
      ),
    );

    final ledgerRows = <List<String>>[];
    final allDays = trip.allDays;
    for (final day in allDays) {
      final dayExpenses = bundle.expenses
          .where((e) => normalizeCalendarDate(e.date) == day)
          .toList();
      final dayStr = AppDateFormatters.shortDay(day);

      if (dayExpenses.isEmpty) {
        ledgerRows.add([
          dayStr,
          'No shared expenses',
          '—',
          '—',
          '₹0',
          '—',
        ]);
      } else {
        for (final exp in dayExpenses) {
          final payersStr = exp.payers
              .map((payer) =>
                  '${memberMap[payer.memberId]?.name ?? 'Member'}'
                  '${exp.payers.length > 1 ? ' (${InrFormatter.format(payer.amountPaise)})' : ''}')
              .join(', ');
          final splitStr = exp.splits.length == bundle.members.length
              ? 'All ${bundle.members.length}'
              : exp.splits
                  .map((s) => memberMap[s.memberId]?.name ?? 'Member')
                  .join(', ');
          ledgerRows.add([
            dayStr,
            exp.description,
            exp.category.label,
            payersStr,
            InrFormatter.format(exp.amountPaise),
            splitStr,
          ]);
        }
      }
    }

    final memberRows = <List<String>>[
      for (final m in bundle.members)
        () {
          final bal = summary.memberBalances[m.id];
          final paid = bal?.totalPaidPaise ?? 0;
          final share = bal?.totalSharePaise ?? 0;
          final net = bal?.remainingNetPaise ?? 0;
          return [
            '${m.name}${m.isOwner ? ' (You)' : m.isGuest ? ' (Guest)' : ''}',
            InrFormatter.format(paid),
            InrFormatter.format(share),
            InrFormatter.formatSigned(net),
            net > 0
                ? 'Gets back'
                : net < 0
                    ? 'Owes'
                    : 'Settled',
          ];
        }(),
    ];

    final categoryEntries = summary.insights.categoryTotalsPaise.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final categoryRows = <List<String>>[
      if (categoryEntries.isEmpty)
        ['No expenses', '₹0', '0%']
      else
        for (final entry in categoryEntries)
          [
            entry.key.label,
            InrFormatter.format(entry.value),
            summary.totalSpendPaise == 0
                ? '0%'
                : '${((entry.value / summary.totalSpendPaise) * 100).toStringAsFixed(1)}%',
          ],
    ];

    final settlementRows = <List<String>>[
      for (final s in bundle.settlements)
        [
          memberMap[s.fromMemberId]?.name ?? 'Member',
          memberMap[s.toMemberId]?.name ?? 'Member',
          InrFormatter.format(s.amountPaise),
          s.paidAt != null
              ? 'Settled (${AppDateFormatters.shortDay(s.paidAt!)})'
              : 'Settled',
        ],
      for (final t in summary.suggestedTransfers)
        [
          memberMap[t.fromMemberId]?.name ?? 'Member',
          memberMap[t.toMemberId]?.name ?? 'Member',
          InrFormatter.format(t.amountPaise),
          'Pending',
        ],
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => ctx.pageNumber == 1
            ? pw.SizedBox()
            : pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 8),
                margin: const pw.EdgeInsets.only(bottom: 10),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: _slateBorder, width: 0.5),
                  ),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'TripKhata · ${trip.name}',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: _teal,
                      ),
                    ),
                    pw.Text(
                      AppDateFormatters.dateRange(trip.startDate, trip.endDate),
                      style: const pw.TextStyle(fontSize: 9, color: _slateMuted),
                    ),
                  ],
                ),
              ),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: _slateBorder, width: 0.5),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Generated on ${AppDateFormatters.timestamp(now)}',
                style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
              ),
              pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
              ),
            ],
          ),
        ),
        build: (ctx) => [
          // Header banner
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _slateSurface,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _slateBorder, width: 0.75),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'TRIPKHATA FINAL REPORT',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: _teal,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            trip.name,
                            style: pw.TextStyle(
                              fontSize: 18,
                              fontWeight: pw.FontWeight.bold,
                              color: _slateText,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            '${AppDateFormatters.dateRange(trip.startDate, trip.endDate)}'
                            '${trip.destination != null && trip.destination!.isNotEmpty ? ' · ${trip.destination}' : ''}',
                            style: const pw.TextStyle(
                              fontSize: 10,
                              color: _slateMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.white,
                        borderRadius: pw.BorderRadius.circular(99),
                        border: pw.Border.all(color: _slateBorder),
                      ),
                      child: pw.Text(
                        trip.statusAt().label,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: _teal,
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  'Members (${bundle.members.length}): ${bundle.members.map((m) => m.name).join(', ')}',
                  style: const pw.TextStyle(fontSize: 9.5, color: _slateMuted),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Summary Totals Row
          pw.Row(
            children: [
              _summaryBox('Total Spent', InrFormatter.format(summary.totalSpendPaise)),
              pw.SizedBox(width: 8),
              _summaryBox(
                'Group Avg / Person',
                InrFormatter.format(summary.groupAveragePaise),
              ),
              pw.SizedBox(width: 8),
              _summaryBox(
                'Expense Days',
                '${summary.insights.expenseDaysCount} of ${summary.insights.totalDaysCount} days',
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // Per-member statement
          pw.Text(
            'Per-Member Statement (Actual Share vs Paid)',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _slateText,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const ['Member', 'Paid', 'Actual Share', 'Remaining Net', 'Status'],
            data: memberRows,
            headerCount: 1,
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _slateText,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9, color: _slateText),
            headerDecoration: const pw.BoxDecoration(color: _slateSurface),
            border: pw.TableBorder.all(color: _slateBorder, width: 0.5),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerLeft,
            },
            headerAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerLeft,
            },
          ),
          pw.SizedBox(height: 16),

          // Category breakdown
          pw.Text(
            'Category Breakdown',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _slateText,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const ['Category', 'Amount', 'Share'],
            data: categoryRows,
            headerCount: 1,
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _slateText,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9, color: _slateText),
            headerDecoration: const pw.BoxDecoration(color: _slateSurface),
            border: pw.TableBorder.all(color: _slateBorder, width: 0.5),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
            },
            headerAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
            },
          ),
          pw.SizedBox(height: 16),

          // Day-by-day ledger (including empty days)
          pw.Text(
            'Day-by-Day Expense Ledger',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _slateText,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Date',
              'Description',
              'Category',
              'Paid By',
              'Amount',
              'Split Among',
            ],
            data: ledgerRows,
            headerCount: 1,
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _slateText,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8.5, color: _slateText),
            headerDecoration: const pw.BoxDecoration(color: _slateSurface),
            oddRowDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF8FAFC),
            ),
            border: pw.TableBorder.all(color: _slateBorder, width: 0.5),
            columnWidths: const {
              0: pw.FixedColumnWidth(46),
              1: pw.FlexColumnWidth(2.4),
              2: pw.FixedColumnWidth(58),
              3: pw.FlexColumnWidth(1.5),
              4: pw.FixedColumnWidth(62),
              5: pw.FlexColumnWidth(1.4),
            },
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerLeft,
            },
            headerAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerLeft,
            },
          ),
          pw.SizedBox(height: 16),

          // Settlements
          pw.Text(
            'Settlements',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _slateText,
            ),
          ),
          pw.SizedBox(height: 6),
          if (settlementRows.isEmpty)
            pw.Text(
              'No settlement transfers required — all balances are clear.',
              style: pw.TextStyle(fontSize: 9.5, color: _green),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: const ['From', 'To', 'Amount', 'Status'],
              data: settlementRows,
              headerCount: 1,
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _slateText,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9, color: _slateText),
              headerDecoration: const pw.BoxDecoration(color: _slateSurface),
              border: pw.TableBorder.all(color: _slateBorder, width: 0.5),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerLeft,
              },
              headerAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerLeft,
              },
              textStyleBuilder: (col, value, row) {
                if (col == 3 && value is String) {
                  if (value.startsWith('Settled')) {
                    return pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _green,
                    );
                  }
                  return pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _red,
                  );
                }
                return null;
              },
            ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _summaryBox(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: _slateSurface,
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: _slateBorder, width: 0.5),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: _slateText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String safeFileName(String tripName, String ext) {
    final sanitized = tripName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final base = sanitized.isEmpty ? 'tripkhata_report' : sanitized;
    return '${base}_report.$ext';
  }

  static Future<Uri?> savePdfBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    return FilePicker.saveFile(
      dialogTitle: 'Save TripKhata PDF Report',
      fileName: fileName,
      bytes: bytes,
    );
  }

  static Future<void> sharePdfBytes({
    required Uint8List bytes,
    required String fileName,
    required String tripName,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final file = File(p.join(tempDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        text: 'TripKhata final expense report for $tripName',
      ),
    );
  }
}
