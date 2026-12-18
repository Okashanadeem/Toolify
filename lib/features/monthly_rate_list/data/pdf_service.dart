import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/monthly_record.dart';
import '../models/rate_item.dart';
import '../models/rate_section.dart';

sealed class _TableRowEntry {}

class _SectionHeaderEntry extends _TableRowEntry {
  _SectionHeaderEntry(this.title);
  final String title;
}

class _ItemRowEntry extends _TableRowEntry {
  _ItemRowEntry(this.item, this.qty);
  final RateItem item;
  final int qty;
}

class _SectionTotalEntry extends _TableRowEntry {
  _SectionTotalEntry(this.totalQty, this.totalAmount);
  final int totalQty;
  final int totalAmount;
}

class _SectionSummaryRow {
  const _SectionSummaryRow({
    required this.index,
    required this.name,
    required this.totalQty,
    required this.totalAmount,
  });

  final int index;
  final String name;
  final int totalQty;
  final int totalAmount;
}

class PdfService {
  PdfService._();

  static const int _maxRowsPerColumn = 27;

  static Future<Uint8List> buildRateListPdfBytes({
    required MonthlyRecord record,
    required List<RateSection> sections,
    required List<RateItem> items,
  }) async {
    final regularData =
        await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf');
    final boldData =
        await rootBundle.load('assets/fonts/NotoNaskhArabic-Bold.ttf');
    final fontRegular = pw.Font.ttf(regularData);
    final fontBold = pw.Font.ttf(boldData);

    final theme = pw.ThemeData.withFont(
      base: fontRegular,
      bold: fontBold,
    );

    final pdf = pw.Document(theme: theme);
    final parsedDate =
        DateTime.tryParse('${record.sheetDate}T00:00:00') ?? DateTime.now();
    final dateDisplay = DateFormat('dd/MM/yyyy').format(parsedDate);

    final sortedSections = [...sections]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    // Build flat entries per section and paginate into columns (Right then Left)
    final allColumns = <List<_TableRowEntry>>[];
    var currentColumn = <_TableRowEntry>[];

    final sectionSummaries = <_SectionSummaryRow>[];
    int grandQty = 0;
    int grandAmount = 0;

    for (var sIdx = 0; sIdx < sortedSections.length; sIdx++) {
      final sec = sortedSections[sIdx];
      final secItems = items.where((i) => i.sectionId == sec.id).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      int secQty = 0;
      int secAmount = 0;
      for (final item in secItems) {
        final q = record.quantities[item.id] ?? 0;
        secQty += q;
        if (item.price > 0 && q > 0) {
          secAmount += q * item.price;
        }
      }

      grandQty += secQty;
      grandAmount += secAmount;
      sectionSummaries.add(
        _SectionSummaryRow(
          index: sIdx + 1,
          name: sec.name,
          totalQty: secQty,
          totalAmount: secAmount,
        ),
      );

      final secEntries = <_TableRowEntry>[
        _SectionHeaderEntry(sec.name),
        for (final item in secItems)
          _ItemRowEntry(item, record.quantities[item.id] ?? 0),
        _SectionTotalEntry(secQty, secAmount),
      ];

      // If whole section fits in remaining space, keep it together; otherwise split cleanly
      if (currentColumn.isNotEmpty &&
          currentColumn.length + secEntries.length > _maxRowsPerColumn &&
          secEntries.length <= _maxRowsPerColumn) {
        allColumns.add(currentColumn);
        currentColumn = <_TableRowEntry>[];
      }

      for (final entry in secEntries) {
        if (currentColumn.length >= _maxRowsPerColumn) {
          allColumns.add(currentColumn);
          currentColumn = <_TableRowEntry>[];
        }
        currentColumn.add(entry);
      }
    }

    if (currentColumn.isNotEmpty) {
      allColumns.add(currentColumn);
    }

    // Pair columns into A4 pages: Right column = even index, Left column = odd index
    if (allColumns.isNotEmpty) {
      for (var i = 0; i < allColumns.length; i += 2) {
        final rightCol = allColumns[i];
        final leftCol = i + 1 < allColumns.length ? allColumns[i + 1] : null;
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(20),
            build: (ctx) => _buildTwoColumnPage(
              title: 'فہرست کتب  —  تاریخ: $dateDisplay',
              rightEntries: rightCol,
              leftEntries: leftCol,
              fontBold: fontBold,
            ),
          ),
        );
      }
    }

    // Summary Page (خلاصہ حساب)
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (ctx) => _buildSummaryPage(
          dateDisplay: dateDisplay,
          summaries: sectionSummaries,
          grandQty: grandQty,
          grandAmount: grandAmount,
          record: record,
          fontBold: fontBold,
        ),
      ),
    );

    return pdf.save();
  }

  static Future<File> savePdfToTemp({
    required MonthlyRecord record,
    required List<RateSection> sections,
    required List<RateItem> items,
  }) async {
    final bytes = await buildRateListPdfBytes(
      record: record,
      sections: sections,
      items: items,
    );
    final parsedDate =
        DateTime.tryParse('${record.sheetDate}T00:00:00') ?? DateTime.now();
    final fileName =
        'Rate-List-${DateFormat('dd-MMMM-yyyy').format(parsedDate)}.pdf';
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static pw.Widget _buildTwoColumnPage({
    required String title,
    required List<_TableRowEntry> rightEntries,
    required List<_TableRowEntry>? leftEntries,
    required pw.Font fontBold,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _headerBox(title, fontBold),
        pw.SizedBox(height: 8),
        pw.Expanded(
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: leftEntries != null
                    ? _buildHalfTable(leftEntries, fontBold)
                    : pw.SizedBox(),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: _buildHalfTable(rightEntries, fontBold),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _headerBox(String text, pw.Font fontBold) {
    return pw.Container(
      height: 36,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 1.5),
      ),
      child: pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Text(
          text,
          style: pw.TextStyle(font: fontBold, fontSize: 13),
        ),
      ),
    );
  }

  static pw.Widget _buildHalfTable(
    List<_TableRowEntry> entries,
    pw.Font fontBold,
  ) {
    const numFmt = pw.TextStyle(fontSize: 9);
    final rows = <pw.TableRow>[];

    // Column header row (RTL order: رقم, تعداد, قیمت, فہرست کتب, کمپیوٹر کوڈ)
    // Displayed in LTR Table with RTL text inside cells so column 0 is rightmost?
    // In pdf package Table, columns go left-to-right.
    // In HTML `<table dir="rtl">`, col 0 (کمپیوٹر کوڈ) is on the RIGHT, and col 4 (رقم) is on the LEFT!
    // So in LTR Table columns [0..4] from left to right:
    // [0: رقم, 1: تعداد, 2: قیمت, 3: فہرست کتب, 4: کمپیوٹر کوڈ]
    rows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.white),
        children: [
          _cell('رقم', bold: true, fontBold: fontBold, fontSize: 8.5),
          _cell('تعداد', bold: true, fontBold: fontBold, fontSize: 8.5),
          _cell('قیمت', bold: true, fontBold: fontBold, fontSize: 8.5),
          _cell('فہرست کتب', bold: true, fontBold: fontBold, fontSize: 8.5),
          _cell('کمپیوٹر کوڈ', bold: true, fontBold: fontBold, fontSize: 7.5),
        ],
      ),
    );

    for (final entry in entries) {
      if (entry is _SectionHeaderEntry) {
        rows.add(
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.black),
            children: [
              pw.SizedBox(),
              pw.SizedBox(),
              pw.SizedBox(),
              pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                alignment: pw.Alignment.center,
                child: pw.Directionality(
                  textDirection: pw.TextDirection.rtl,
                  child: pw.Text(
                    entry.title,
                    style: pw.TextStyle(
                      font: fontBold,
                      fontSize: 9.5,
                      color: PdfColors.white,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
              pw.SizedBox(),
            ],
          ),
        );
      } else if (entry is _ItemRowEntry) {
        final item = entry.item;
        final q = entry.qty;
        final amt = (q > 0 && item.price > 0) ? (q * item.price) : 0;
        rows.add(
          pw.TableRow(
            children: [
              _cell(amt > 0 ? '$amt' : '',
                  bold: true, fontBold: fontBold, style: numFmt, isRtl: false),
              _cell(q > 0 ? '$q' : '',
                  bold: true, fontBold: fontBold, style: numFmt, isRtl: false),
              _cell(item.price > 0 ? '${item.price}' : '-',
                  bold: true, fontBold: fontBold, style: numFmt, isRtl: false),
              _cell(item.name,
                  fontSize: 8.5,
                  align: pw.Alignment.centerRight,
                  isRtl: true),
              _cell(item.code,
                  bold: true, fontBold: fontBold, fontSize: 8, isRtl: false),
            ],
          ),
        );
      } else if (entry is _SectionTotalEntry) {
        rows.add(
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFE4E4E4),
            ),
            children: [
              _cell('${entry.totalAmount}',
                  bold: true, fontBold: fontBold, fontSize: 9.5, isRtl: false),
              _cell('${entry.totalQty}',
                  bold: true, fontBold: fontBold, fontSize: 9.5, isRtl: false),
              _cell('', bold: true, fontBold: fontBold),
              _cell('کل رقم', bold: true, fontBold: fontBold, fontSize: 9.5),
              _cell('', bold: true, fontBold: fontBold),
            ],
          ),
        );
      }
    }

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.black, width: 1),
      columnWidths: const {
        0: pw.FixedColumnWidth(44), // رقم
        1: pw.FixedColumnWidth(30), // تعداد
        2: pw.FixedColumnWidth(32), // قیمت
        3: pw.FlexColumnWidth(), // فہرست کتب
        4: pw.FixedColumnWidth(34), // کمپیوٹر کوڈ
      },
      children: rows,
    );
  }

  static pw.Widget _buildSummaryPage({
    required String dateDisplay,
    required List<_SectionSummaryRow> summaries,
    required int grandQty,
    required int grandAmount,
    required MonthlyRecord record,
    required pw.Font fontBold,
  }) {
    final totalDeductions = grandAmount + record.borrowed + record.cashAvailable;
    final remaining = record.budget - totalDeductions;
    final verdict = remaining > 0
        ? 'اضافہ ▲  (رقم بچ گئی)'
        : remaining < 0
            ? 'کمی ▼  (رقم کم پڑ گئی)'
            : 'برابر  (کچھ باقی نہیں)';

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _headerBox('خلاصہ حساب  —  تاریخ: $dateDisplay', fontBold),
        pw.SizedBox(height: 10),

        // Section-wise summary box
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 1.5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                color: PdfColors.black,
                padding: const pw.EdgeInsets.symmetric(vertical: 6),
                alignment: pw.Alignment.center,
                child: pw.Directionality(
                  textDirection: pw.TextDirection.rtl,
                  child: pw.Text(
                    'سیکشن وار کل رقم',
                    style: pw.TextStyle(
                      font: fontBold,
                      fontSize: 12,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              ),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.black, width: 1),
                columnWidths: const {
                  0: pw.FixedColumnWidth(110), // کل رقم
                  1: pw.FixedColumnWidth(80), // کل تعداد
                  2: pw.FlexColumnWidth(), // سیکشن
                  3: pw.FixedColumnWidth(52), // نمبر شمار
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.black),
                    children: [
                      _cell('کل رقم',
                          bold: true,
                          fontBold: fontBold,
                          color: PdfColors.white,
                          fontSize: 10),
                      _cell('کل تعداد',
                          bold: true,
                          fontBold: fontBold,
                          color: PdfColors.white,
                          fontSize: 10),
                      _cell('سیکشن',
                          bold: true,
                          fontBold: fontBold,
                          color: PdfColors.white,
                          fontSize: 10),
                      _cell('نمبر شمار',
                          bold: true,
                          fontBold: fontBold,
                          color: PdfColors.white,
                          fontSize: 10),
                    ],
                  ),
                  for (final s in summaries)
                    pw.TableRow(
                      children: [
                        _cell('${s.totalAmount}',
                            bold: true,
                            fontBold: fontBold,
                            fontSize: 10,
                            isRtl: false),
                        _cell('${s.totalQty}',
                            bold: true,
                            fontBold: fontBold,
                            fontSize: 10,
                            isRtl: false),
                        _cell(s.name,
                            fontSize: 10,
                            align: pw.Alignment.centerRight,
                            isRtl: true),
                        _cell('${s.index}',
                            bold: true,
                            fontBold: fontBold,
                            fontSize: 10,
                            isRtl: false),
                      ],
                    ),
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFFE4E4E4),
                    ),
                    children: [
                      _cell('$grandAmount',
                          bold: true,
                          fontBold: fontBold,
                          fontSize: 11,
                          isRtl: false),
                      _cell('$grandQty',
                          bold: true,
                          fontBold: fontBold,
                          fontSize: 11,
                          isRtl: false),
                      _cell('تمام سیکشنز کی کل رقم',
                          bold: true, fontBold: fontBold, fontSize: 10.5),
                      _cell('', bold: true, fontBold: fontBold),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 12),

        // Account Summary Box (حساب کا خلاصہ)
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 1.5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                color: PdfColors.black,
                padding: const pw.EdgeInsets.symmetric(vertical: 6),
                alignment: pw.Alignment.center,
                child: pw.Directionality(
                  textDirection: pw.TextDirection.rtl,
                  child: pw.Text(
                    'حساب کا خلاصہ',
                    style: pw.TextStyle(
                      font: fontBold,
                      fontSize: 12,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              ),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.black, width: 1),
                columnWidths: const {
                  0: pw.FixedColumnWidth(140),
                  1: pw.FlexColumnWidth(),
                },
                children: [
                  _accountRow('کل بیلنس (ادارے کی طرف سے دی گئی رقم)',
                      '${record.budget}', fontBold),
                  _accountRow(
                      'منہا: تمام سیکشنز کی کل رقم', '$grandAmount', fontBold),
                  _accountRow('منہا: قرض', '${record.borrowed}', fontBold),
                  _accountRow(
                      'منہا: دستیاب نقد', '${record.cashAvailable}', fontBold),
                  _accountRow('کل منہا رقم', '$totalDeductions', fontBold,
                      highlight: true),
                  _accountRow(
                      'باقی رقم  (کل بیلنس − کل منہا رقم)',
                      '${remaining.abs()}',
                      fontBold,
                      highlight: true),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 12),
                alignment: pw.Alignment.center,
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFE4E4E4),
                  border: pw.Border(
                    top: pw.BorderSide(color: PdfColors.black, width: 2),
                  ),
                ),
                child: pw.Directionality(
                  textDirection: pw.TextDirection.rtl,
                  child: pw.Text(
                    verdict,
                    style: pw.TextStyle(font: fontBold, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.TableRow _accountRow(
    String label,
    String value,
    pw.Font fontBold, {
    bool highlight = false,
  }) {
    final bg = highlight
        ? const PdfColor.fromInt(0xFFE4E4E4)
        : PdfColors.white;
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: bg),
      children: [
        _cell(value,
            bold: true, fontBold: fontBold, fontSize: 11.5, isRtl: false),
        _cell(label,
            bold: highlight,
            fontBold: fontBold,
            fontSize: 10.5,
            align: pw.Alignment.centerRight,
            isRtl: true),
      ],
    );
  }

  static pw.Widget _cell(
    String text, {
    bool bold = false,
    pw.Font? fontBold,
    double fontSize = 9,
    pw.Alignment align = pw.Alignment.center,
    PdfColor color = PdfColors.black,
    pw.TextStyle? style,
    bool isRtl = true,
  }) {
    final effectiveStyle = (style ?? const pw.TextStyle()).copyWith(
      font: bold ? fontBold : null,
      fontSize: fontSize,
      color: color,
    );
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
      alignment: align,
      child: pw.Directionality(
        textDirection: isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        child: pw.Text(
          text,
          style: effectiveStyle,
          maxLines: 2,
          overflow: pw.TextOverflow.clip,
        ),
      ),
    );
  }
}
