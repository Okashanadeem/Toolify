import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_tools/features/monthly_rate_list/data/csv_service.dart';
import 'package:my_tools/features/monthly_rate_list/data/pdf_service.dart';
import 'package:my_tools/features/monthly_rate_list/data/rate_list_storage.dart';
import 'package:my_tools/features/monthly_rate_list/models/monthly_record.dart';
import 'package:my_tools/features/monthly_rate_list/models/rate_item.dart';
import 'package:my_tools/features/monthly_rate_list/models/rate_section.dart';
import 'package:my_tools/main.dart';

void main() {
  testWidgets('Toolify app renders Home page and tools list',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyToolsApp());

    expect(find.text('Toolify'), findsOneWidget);
    expect(find.text('Welcome to Toolify'), findsOneWidget);
    expect(find.text('AVAILABLE TOOLS'), findsOneWidget);
    expect(find.text('Monthly Rate List'), findsOneWidget);
    expect(find.text('Late Attendance Tracker'), findsOneWidget);
  });

  test('RateListStore starts empty with no placeholder items and persists CRUD',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('rate_list_test_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final store = RateListStore.instance;
    store.resetForTest();
    store.testDirectory = tempDir;

    await store.load(force: true);
    expect(store.sections, isEmpty);
    expect(store.items, isEmpty);
    expect(store.records, isEmpty);

    final sec = await store.addSection('نصاب برائے شعبہ روضہ');
    final item = await store.addItem(
      sectionId: sec.id,
      code: '002',
      name: 'مائی فرسٹ لرننگ بک',
      price: 130,
    );

    expect(store.sections.length, 1);
    expect(store.items.length, 1);

    final rec = await store.createMonthlyRecord(
      sheetDate: '2026-12-18',
      balance: 5000,
      cashMoney: 500,
    );
    final updated = rec.copyWith(quantities: {item.id: 10});
    await store.updateMonthlyRecord(updated);

    expect(updated.totalUnits(store.orderedItems), 10);
    expect(updated.stockAmount(store.orderedItems), 1300);
    expect(updated.totalAmount(store.orderedItems), 1800);
    expect(updated.remainingBalance(store.orderedItems), 3200);

    await store.finalizeMonthlyRecord(rec.id);
    expect(store.savedRecords.length, 1);
    expect(store.activeDraft, isNull);
  });

  test('CsvService parses full and section CSVs and exports UTF-8 CSV', () {
    final fullCsv = CsvService.generateDemoCsv();
    final preview = CsvService.parseAndValidate(
      rawCsv: fullCsv,
      existingSections: const [],
    );
    expect(preview.hasErrors, isFalse);
    expect(preview.rows.length, 6);
    expect(preview.newSectionNames.length, 4);

    final sectionCsv = CsvService.generateDemoCsv(sectionName: 'Custom');
    final secPreview = CsvService.parseAndValidate(
      rawCsv: sectionCsv,
      existingSections: const [],
      targetSectionName: 'Custom',
    );
    expect(secPreview.hasErrors, isFalse);
    expect(secPreview.rows.length, 3);
    expect(secPreview.rows.every((r) => r.sectionName == 'Custom'), isTrue);

    final xlsxBytes = CsvService.generateDemoXlsxBytes();
    final xlsxPreview = CsvService.parseAndValidateXlsx(
      bytes: xlsxBytes,
      existingSections: const [],
    );
    expect(xlsxPreview.hasErrors, isFalse);
    expect(xlsxPreview.rows.length, 6);
    expect(xlsxPreview.newSectionNames.length, 4);
  });

  test('PdfService generates A4 PDF with mixed Urdu, English & punctuation',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    const sections = [
      RateSection(id: 's1', name: 'نصاب برائے شعبہ روضہ', sortOrder: 0),
    ];
    const items = [
      RateItem(
        id: 'i1',
        sectionId: 's1',
        code: '058-A',
        name: 'کلر پنسل (Color pencil)',
        price: 300,
        sortOrder: 0,
      ),
      RateItem(
        id: 'i2',
        sectionId: 's1',
        code: '066',
        name: 'اقرا کلرنگ/ڈرائنگ بک: لیول 1',
        price: 0,
        sortOrder: 1,
      ),
    ];
    const record = MonthlyRecord(
      id: 'r1',
      sheetDate: '2026-12-18',
      balance: 5000,
      cashMoney: 200,
      quantities: {'i1': 3, 'i2': 2},
      currentIndex: 0,
      isFinalized: true,
      updatedAt: '2026-12-18T00:00:00',
    );

    final bytes = await PdfService.buildRateListPdfBytes(
      record: record,
      sections: sections,
      items: items,
    );
    expect(bytes.length, greaterThan(1000));
  });
}
