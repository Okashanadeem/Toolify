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
    final arabicRegData =
        await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf');
    final arabicBoldData =
        await rootBundle.load('assets/fonts/NotoNaskhArabic-Bold.ttf');
    final latinRegData =
        await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final latinBoldData =
        await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');

    final fontArabicReg = pw.Font.ttf(arabicRegData);
    final fontArabicBold = pw.Font.ttf(arabicBoldData);
    final fontLatinReg = pw.Font.ttf(latinRegData);
    final fontLatinBold = pw.Font.ttf(latinBoldData);

    final theme = pw.ThemeData.withFont(
      base: fontArabicReg,
      bold: fontArabicBold,
      fontFallback: [fontLatinReg, fontLatinBold],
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

      // Keep a section together in the same column if it fits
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
            fontArabicBold: fontArabicBold,
            fontLatinBold: fontLatinBold,
          ),
        ),
      );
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
          fontArabicBold: fontArabicBold,
          fontLatinBold: fontLatinBold,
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
    required pw.Font fontArabicBold,
    required pw.Font fontLatinBold,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _headerBox(title, fontArabicBold),
        pw.SizedBox(height: 8),
        pw.Expanded(
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: leftEntries != null
                    ? _buildHalfColumn(
                        leftEntries, fontArabicBold, fontLatinBold)
                    : pw.SizedBox(),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: _buildHalfColumn(
                    rightEntries, fontArabicBold, fontLatinBold),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _headerBox(String text, pw.Font fontArabicBold) {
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
          style: pw.TextStyle(font: fontArabicBold, fontSize: 13),
        ),
      ),
    );
  }

  static pw.Widget _buildHalfColumn(
    List<_TableRowEntry> entries,
    pw.Font fontArabicBold,
    pw.Font fontLatinBold,
  ) {
    const double colAmtW = 44;
    const double colQtyW = 30;
    const double colPriceW = 32;
    const double colCodeW = 34;

    final blocks = <pw.Widget>[];

    // Column Header Row (matching HTML .ch: white bg, black bold text)
    blocks.add(
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.black, width: 1),
        columnWidths: const {
          0: pw.FixedColumnWidth(colAmtW),
          1: pw.FixedColumnWidth(colQtyW),
          2: pw.FixedColumnWidth(colPriceW),
          3: pw.FlexColumnWidth(),
          4: pw.FixedColumnWidth(colCodeW),
        },
        children: [
          pw.TableRow(
            children: [
              _cell('رقم', bold: true, fontBold: fontArabicBold, fontSize: 8.5),
              _cell('تعداد',
                  bold: true, fontBold: fontArabicBold, fontSize: 8.5),
              _cell('قیمت', bold: true, fontBold: fontArabicBold, fontSize: 8.5),
              _cell('فہرست کتب',
                  bold: true, fontBold: fontArabicBold, fontSize: 8.5),
              _cell('کمپیوٹر کوڈ',
                  bold: true, fontBold: fontArabicBold, fontSize: 7.5),
            ],
          ),
        ],
      ),
    );

    // Group consecutive _ItemRowEntry into a single Table, while rendering
    // _SectionHeaderEntry as full-width black banner and _SectionTotalEntry as merged 3-cell row.
    var itemRows = <pw.TableRow>[];

    void flushItemRows() {
      if (itemRows.isEmpty) return;
      blocks.add(
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.black, width: 1),
          columnWidths: const {
            0: pw.FixedColumnWidth(colAmtW),
            1: pw.FixedColumnWidth(colQtyW),
            2: pw.FixedColumnWidth(colPriceW),
            3: pw.FlexColumnWidth(),
            4: pw.FixedColumnWidth(colCodeW),
          },
          children: itemRows,
        ),
      );
      itemRows = <pw.TableRow>[];
    }

    for (final entry in entries) {
      if (entry is _SectionHeaderEntry) {
        flushItemRows();
        blocks.add(
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
            decoration: pw.BoxDecoration(
              color: PdfColors.black,
              border: pw.Border.all(color: PdfColors.black, width: 1),
            ),
            alignment: pw.Alignment.center,
            child: pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: pw.Text(
                entry.title,
                style: pw.TextStyle(
                  font: fontArabicBold,
                  fontSize: 9.5,
                  color: PdfColors.white,
                ),
                maxLines: 1,
              ),
            ),
          ),
        );
      } else if (entry is _ItemRowEntry) {
        final item = entry.item;
        final q = entry.qty;
        final amt = (q > 0 && item.price > 0) ? (q * item.price) : 0;
        itemRows.add(
          pw.TableRow(
            children: [
              _cell(amt > 0 ? '$amt' : '',
                  bold: true,
                  fontBold: fontLatinBold,
                  fontSize: 9,
                  isRtl: false),
              _cell(q > 0 ? '$q' : '',
                  bold: true,
                  fontBold: fontLatinBold,
                  fontSize: 9,
                  isRtl: false),
              _cell(item.price > 0 ? '${item.price}' : '-',
                  bold: true,
                  fontBold: fontLatinBold,
                  fontSize: 9,
                  isRtl: false),
              _cell(item.name,
                  fontSize: 8.5,
                  align: pw.Alignment.centerRight,
                  isRtl: _containsRtl(item.name)),
              _cell(item.code,
                  bold: true,
                  fontBold: fontLatinBold,
                  fontSize: 8,
                  isRtl: false),
            ],
          ),
        );
      } else if (entry is _SectionTotalEntry) {
        flushItemRows();
        blocks.add(
          pw.Container(
            decoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFE4E4E4),
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.black, width: 1.8),
                left: pw.BorderSide(color: PdfColors.black, width: 1),
                right: pw.BorderSide(color: PdfColors.black, width: 1),
                bottom: pw.BorderSide(color: PdfColors.black, width: 1),
              ),
            ),
            child: pw.Table(
              border: const pw.TableBorder(
                verticalInside: pw.BorderSide(color: PdfColors.black, width: 1),
              ),
              columnWidths: const {
                0: pw.FixedColumnWidth(colAmtW),
                1: pw.FixedColumnWidth(colQtyW),
                2: pw.FlexColumnWidth(),
              },
              children: [
                pw.TableRow(
                  children: [
                    _cell('${entry.totalAmount}',
                        bold: true,
                        fontBold: fontLatinBold,
                        fontSize: 9.5,
                        isRtl: false),
                    _cell('${entry.totalQty}',
                        bold: true,
                        fontBold: fontLatinBold,
                        fontSize: 9.5,
                        isRtl: false),
                    _cell('کل رقم',
                        bold: true, fontBold: fontArabicBold, fontSize: 9.5),
                  ],
                ),
              ],
            ),
          ),
        );
      }
    }

    flushItemRows();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: blocks,
    );
  }

  static pw.Widget _buildSummaryPage({
    required String dateDisplay,
    required List<_SectionSummaryRow> summaries,
    required int grandQty,
    required int grandAmount,
    required MonthlyRecord record,
    required pw.Font fontArabicBold,
    required pw.Font fontLatinBold,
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
        _headerBox('خلاصہ حساب  —  تاریخ: $dateDisplay', fontArabicBold),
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
                      font: fontArabicBold,
                      fontSize: 12,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              ),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.black, width: 1),
                columnWidths: const {
                  0: pw.FixedColumnWidth(110),
                  1: pw.FixedColumnWidth(80),
                  2: pw.FlexColumnWidth(),
                  3: pw.FixedColumnWidth(52),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.black),
                    children: [
                      _cell('کل رقم',
                          bold: true,
                          fontBold: fontArabicBold,
                          color: PdfColors.white,
                          fontSize: 10),
                      _cell('کل تعداد',
                          bold: true,
                          fontBold: fontArabicBold,
                          color: PdfColors.white,
                          fontSize: 10),
                      _cell('سیکشن',
                          bold: true,
                          fontBold: fontArabicBold,
                          color: PdfColors.white,
                          fontSize: 10),
                      _cell('نمبر شمار',
                          bold: true,
                          fontBold: fontArabicBold,
                          color: PdfColors.white,
                          fontSize: 10),
                    ],
                  ),
                  for (final s in summaries)
                    pw.TableRow(
                      children: [
                        _cell('${s.totalAmount}',
                            bold: true,
                            fontBold: fontLatinBold,
                            fontSize: 10,
                            isRtl: false),
                        _cell('${s.totalQty}',
                            bold: true,
                            fontBold: fontLatinBold,
                            fontSize: 10,
                            isRtl: false),
                        _cell(s.name,
                            fontSize: 10,
                            align: pw.Alignment.centerRight,
                            isRtl: _containsRtl(s.name)),
                        _cell('${s.index}',
                            bold: true,
                            fontBold: fontLatinBold,
                            fontSize: 10,
                            isRtl: false),
                      ],
                    ),
                ],
              ),
              // Merged footer row: تمام سیکشنز کی کل رقم
              pw.Container(
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFE4E4E4),
                  border: pw.Border(
                    top: pw.BorderSide(color: PdfColors.black, width: 1.8),
                  ),
                ),
                child: pw.Table(
                  border: const pw.TableBorder(
                    verticalInside:
                        pw.BorderSide(color: PdfColors.black, width: 1),
                  ),
                  columnWidths: const {
                    0: pw.FixedColumnWidth(110),
                    1: pw.FixedColumnWidth(80),
                    2: pw.FlexColumnWidth(),
                  },
                  children: [
                    pw.TableRow(
                      children: [
                        _cell('$grandAmount',
                            bold: true,
                            fontBold: fontLatinBold,
                            fontSize: 11,
                            isRtl: false),
                        _cell('$grandQty',
                            bold: true,
                            fontBold: fontLatinBold,
                            fontSize: 11,
                            isRtl: false),
                        _cell('تمام سیکشنز کی کل رقم',
                            bold: true,
                            fontBold: fontArabicBold,
                            fontSize: 10.5),
                      ],
                    ),
                  ],
                ),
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
                      font: fontArabicBold,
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
                  _accountRow(
                    'کل بیلنس (ادارے کی طرف سے دی گئی رقم)',
                    '${record.budget}',
                    fontArabicBold,
                    fontLatinBold,
                  ),
                  _accountRow(
                    'منہا: تمام سیکشنز کی کل رقم',
                    '$grandAmount',
                    fontArabicBold,
                    fontLatinBold,
                  ),
                  _accountRow(
                    'منہا: قرض',
                    '${record.borrowed}',
                    fontArabicBold,
                    fontLatinBold,
                  ),
                  _accountRow(
                    'منہا: دستیاب نقد',
                    '${record.cashAvailable}',
                    fontArabicBold,
                    fontLatinBold,
                  ),
                  _accountRow(
                    'کل منہا رقم',
                    '$totalDeductions',
                    fontArabicBold,
                    fontLatinBold,
                    highlight: true,
                  ),
                  _accountRow(
                    'باقی رقم  (کل بیلنس − کل منہا رقم)',
                    '${remaining.abs()}',
                    fontArabicBold,
                    fontLatinBold,
                    highlight: true,
                  ),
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
                    style: pw.TextStyle(font: fontArabicBold, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static bool _containsRtl(String text) {
    return RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]')
        .hasMatch(text);
  }

  static pw.TableRow _accountRow(
    String label,
    String value,
    pw.Font fontArabicBold,
    pw.Font fontLatinBold, {
    bool highlight = false,
  }) {
    final bg = highlight
        ? const PdfColor.fromInt(0xFFE4E4E4)
        : PdfColors.white;
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: bg),
      children: [
        _cell(value,
            bold: true, fontBold: fontLatinBold, fontSize: 11.5, isRtl: false),
        _cell(label,
            bold: highlight,
            fontBold: fontArabicBold,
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
    bool isRtl = true,
  }) {
    final effectiveStyle = pw.TextStyle(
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
