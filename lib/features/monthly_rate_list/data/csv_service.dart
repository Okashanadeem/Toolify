import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';

import '../models/rate_item.dart';
import '../models/rate_section.dart';

typedef ParsedCsvRow = ({
  String sectionName,
  String code,
  String name,
  int price,
});

class CsvImportPreview {
  const CsvImportPreview({
    required this.rows,
    required this.newSectionNames,
    required this.errors,
  });

  final List<ParsedCsvRow> rows;
  final List<String> newSectionNames;
  final List<String> errors;

  bool get hasErrors => errors.isNotEmpty;
}

class CsvService {
  CsvService._();

  static String generateDemoCsv({String? sectionName}) {
    final sec = (sectionName != null && sectionName.trim().isNotEmpty)
        ? sectionName.trim()
        : null;
    if (sec != null) {
      return '\uFEFFcode,name,price\n'
          '002,مائی فرسٹ لرننگ بک,130\n'
          '004,زبانی نصاب,220\n'
          '008,پنسل (Pencil),250\n';
    }
    return '\uFEFFsection,code,name,price\n'
        'نصاب برائے شعبہ روضہ,002,مائی فرسٹ لرننگ بک,130\n'
        'نصاب برائے شعبہ روضہ,004,زبانی نصاب,220\n'
        'نصاب برائے شعبہ روضہ,008,پنسل (Pencil),250\n'
        'نصاب برائے شعبہ قاعدہ,025,اقرا قاعدہ عربی,80\n'
        'یونیفارم (لڑکا),120,یونیفارم لڑکا سائز 20,1200\n'
        'جوتے (لڑکا),,جوتے سائز 1,750\n';
  }

  static String exportCatalogCsv({
    required List<RateSection> sections,
    required List<RateItem> items,
    String? onlySectionId,
  }) {
    final sectionMap = {for (final s in sections) s.id: s};
    final targetSections = onlySectionId != null
        ? sections.where((s) => s.id == onlySectionId).toList()
        : [...sections]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    final buffer = StringBuffer('\uFEFFsection,code,name,price\n');
    for (final sec in targetSections) {
      final secItems = items.where((i) => i.sectionId == sec.id).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      for (final item in secItems) {
        final sName = sectionMap[item.sectionId]?.name ?? sec.name;
        buffer.writeln(
          '${_escapeField(sName)},${_escapeField(item.code)},${_escapeField(item.name)},${item.price}',
        );
      }
    }
    return buffer.toString();
  }

  static Future<File> writeTempCsvFile(String fileName, String content) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(utf8.encode(content), flush: true);
    return file;
  }

  static Future<File> writeTempBytesFile(
      String fileName, List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static List<int> generateDemoXlsxBytes({String? sectionName}) {
    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];
    final sec = (sectionName != null && sectionName.trim().isNotEmpty)
        ? sectionName.trim()
        : null;

    if (sec != null) {
      sheet.appendRow([
        TextCellValue('code'),
        TextCellValue('name'),
        TextCellValue('price'),
      ]);
      sheet.appendRow([
        TextCellValue('002'),
        TextCellValue('مائی فرسٹ لرننگ بک'),
        const IntCellValue(130),
      ]);
      sheet.appendRow([
        TextCellValue('004'),
        TextCellValue('زبانی نصاب'),
        const IntCellValue(220),
      ]);
      sheet.appendRow([
        TextCellValue('008'),
        TextCellValue('پنسل (Pencil)'),
        const IntCellValue(250),
      ]);
    } else {
      sheet.appendRow([
        TextCellValue('section'),
        TextCellValue('code'),
        TextCellValue('name'),
        TextCellValue('price'),
      ]);
      final sampleRows = [
        ('نصاب برائے شعبہ روضہ', '002', 'مائی فرسٹ لرننگ بک', 130),
        ('نصاب برائے شعبہ روضہ', '004', 'زبانی نصاب', 220),
        ('نصاب برائے شعبہ روضہ', '008', 'پنسل (Pencil)', 250),
        ('نصاب برائے شعبہ قاعدہ', '025', 'اقرا قاعدہ عربی', 80),
        ('یونیفارم (لڑکا)', '120', 'یونیفارم لڑکا سائز 20', 1200),
        ('جوتے (لڑکا)', '', 'جوتے سائز 1', 750),
      ];
      for (final r in sampleRows) {
        sheet.appendRow([
          TextCellValue(r.$1),
          TextCellValue(r.$2),
          TextCellValue(r.$3),
          IntCellValue(r.$4),
        ]);
      }
    }

    return excel.encode() ?? <int>[];
  }

  static List<int> exportCatalogXlsxBytes({
    required List<RateSection> sections,
    required List<RateItem> items,
    String? onlySectionId,
  }) {
    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];
    final sectionMap = {for (final s in sections) s.id: s};
    final targetSections = onlySectionId != null
        ? sections.where((s) => s.id == onlySectionId).toList()
        : [...sections]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    sheet.appendRow([
      TextCellValue('section'),
      TextCellValue('code'),
      TextCellValue('name'),
      TextCellValue('price'),
    ]);

    for (final sec in targetSections) {
      final secItems = items.where((i) => i.sectionId == sec.id).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      for (final item in secItems) {
        final sName = sectionMap[item.sectionId]?.name ?? sec.name;
        sheet.appendRow([
          TextCellValue(sName),
          TextCellValue(item.code),
          TextCellValue(item.name),
          IntCellValue(item.price),
        ]);
      }
    }

    return excel.encode() ?? <int>[];
  }

  static CsvImportPreview parseAndValidateXlsx({
    required List<int> bytes,
    required List<RateSection> existingSections,
    String? targetSectionName,
  }) {
    final Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (_) {
      return const CsvImportPreview(
        rows: [],
        newSectionNames: [],
        errors: ['Could not read Excel (.xlsx) file.'],
      );
    }

    if (excel.tables.isEmpty) {
      return const CsvImportPreview(
        rows: [],
        newSectionNames: [],
        errors: ['Excel workbook has no sheets.'],
      );
    }

    final sheet = excel.tables.values.first;
    final lines = <List<String>>[];
    for (final row in sheet.rows) {
      lines.add(row.map((cell) => _cellToString(cell?.value)).toList());
    }

    return _validateTableRows(
      lines: lines,
      existingSections: existingSections,
      targetSectionName: targetSectionName,
    );
  }

  static String _cellToString(CellValue? value) {
    if (value == null) return '';
    return switch (value) {
      TextCellValue(:final value) => value.text ?? value.toString(),
      IntCellValue(:final value) => '$value',
      DoubleCellValue(:final value) =>
        value == value.roundToDouble() ? '${value.toInt()}' : '$value',
      BoolCellValue(:final value) => '$value',
      DateCellValue(:final year, :final month, :final day) =>
        '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}',
      DateTimeCellValue(:final year, :final month, :final day) =>
        '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}',
      TimeCellValue(:final hour, :final minute) => '$hour:$minute',
      FormulaCellValue(:final formula) => formula,
    };
  }

  static CsvImportPreview parseAndValidate({
    required String rawCsv,
    required List<RateSection> existingSections,
    String? targetSectionName,
  }) {
    var content = rawCsv;
    if (content.startsWith('\uFEFF')) {
      content = content.substring(1);
    }

    final lines = _parseCsvLines(content);
    return _validateTableRows(
      lines: lines,
      existingSections: existingSections,
      targetSectionName: targetSectionName,
    );
  }

  static CsvImportPreview _validateTableRows({
    required List<List<String>> lines,
    required List<RateSection> existingSections,
    String? targetSectionName,
  }) {
    if (lines.isEmpty) {
      return const CsvImportPreview(
        rows: [],
        newSectionNames: [],
        errors: ['File is empty.'],
      );
    }

    final header = lines.first.map((h) => h.trim().toLowerCase()).toList();
    final hasSectionCol = header.contains('section');
    final codeIdx = header.indexOf('code');
    final nameIdx = header.indexOf('name');
    final priceIdx = header.indexOf('price');
    final sectionIdx = header.indexOf('section');

    final errors = <String>[];
    if (nameIdx == -1 || priceIdx == -1) {
      errors.add('Missing required columns: "name" and "price".');
    }
    if (!hasSectionCol &&
        (targetSectionName == null || targetSectionName.trim().isEmpty)) {
      errors.add('Missing required column: "section".');
    }
    if (errors.isNotEmpty) {
      return CsvImportPreview(rows: const [], newSectionNames: const [], errors: errors);
    }

    final existingNames = {for (final s in existingSections) s.name.trim()};
    final newSectionSet = <String>{};
    final parsedRows = <ParsedCsvRow>[];

    for (var i = 1; i < lines.length; i++) {
      final row = lines[i];
      if (row.every((c) => c.trim().isEmpty)) continue;

      final lineNum = i + 1;
      String secName;
      if (hasSectionCol && sectionIdx < row.length && row[sectionIdx].trim().isNotEmpty) {
        secName = row[sectionIdx].trim();
      } else if (targetSectionName != null && targetSectionName.trim().isNotEmpty) {
        secName = targetSectionName.trim();
      } else {
        errors.add('Row $lineNum: Section name is empty.');
        continue;
      }

      final name = nameIdx < row.length ? row[nameIdx].trim() : '';
      if (name.isEmpty) {
        errors.add('Row $lineNum: Item name is empty.');
        continue;
      }

      final code =
          (codeIdx != -1 && codeIdx < row.length) ? row[codeIdx].trim() : '';

      final priceRaw = priceIdx < row.length ? row[priceIdx].trim() : '';
      int price = 0;
      if (priceRaw.isNotEmpty) {
        final parsed = int.tryParse(priceRaw);
        if (parsed == null || parsed < 0) {
          errors.add('Row $lineNum: Invalid price "$priceRaw".');
          continue;
        }
        price = parsed;
      }

      if (!existingNames.contains(secName)) {
        newSectionSet.add(secName);
      }

      parsedRows.add((
        sectionName: secName,
        code: code,
        name: name,
        price: price,
      ));
    }

    if (parsedRows.isEmpty && errors.isEmpty) {
      errors.add('No valid item rows found in CSV.');
    }

    return CsvImportPreview(
      rows: parsedRows,
      newSectionNames: newSectionSet.toList(),
      errors: errors,
    );
  }

  static String _escapeField(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static List<List<String>> _parseCsvLines(String input) {
    final rows = <List<String>>[];
    var currentRow = <String>[];
    final currentField = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            currentField.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          currentField.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          currentRow.add(currentField.toString());
          currentField.clear();
        } else if (ch == '\r') {
          if (i + 1 < input.length && input[i + 1] == '\n') {
            i++;
          }
          currentRow.add(currentField.toString());
          currentField.clear();
          rows.add(currentRow);
          currentRow = [];
        } else if (ch == '\n') {
          currentRow.add(currentField.toString());
          currentField.clear();
          rows.add(currentRow);
          currentRow = [];
        } else {
          currentField.write(ch);
        }
      }
    }

    if (currentField.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(currentField.toString());
      rows.add(currentRow);
    }

    return rows;
  }
}
