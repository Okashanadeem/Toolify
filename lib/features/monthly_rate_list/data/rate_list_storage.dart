import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/monthly_record.dart';
import '../models/rate_item.dart';
import '../models/rate_section.dart';

class RateListStore extends ChangeNotifier {
  RateListStore._();

  static final RateListStore instance = RateListStore._();

  /// Optional directory override for tests.
  Directory? testDirectory;

  bool _loaded = false;
  bool get isLoaded => _loaded;

  List<RateSection> _sections = [];
  List<RateItem> _items = [];
  List<MonthlyRecord> _records = [];

  List<RateSection> get sections => List.unmodifiable(_sections);
  List<RateItem> get items => List.unmodifiable(_items);
  List<MonthlyRecord> get records => List.unmodifiable(_records);

  MonthlyRecord? get activeDraft {
    for (final r in _records) {
      if (!r.isFinalized) return r;
    }
    return null;
  }

  List<MonthlyRecord> get activeDrafts =>
      _records.where((r) => !r.isFinalized).toList()
        ..sort((a, b) {
          final byDate = b.sheetDate.compareTo(a.sheetDate);
          if (byDate != 0) return byDate;
          return b.updatedAt.compareTo(a.updatedAt);
        });

  List<MonthlyRecord> get savedRecords =>
      _records.where((r) => r.isFinalized).toList()
        ..sort((a, b) {
          final byDate = b.sheetDate.compareTo(a.sheetDate);
          if (byDate != 0) return byDate;
          return b.updatedAt.compareTo(a.updatedAt);
        });

  List<MonthlyRecord> get allRecordsSorted {
    final copy = [..._records];
    copy.sort((a, b) {
      final byDate = b.sheetDate.compareTo(a.sheetDate);
      if (byDate != 0) return byDate;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return copy;
  }

  List<RateItem> itemsForSection(String sectionId) {
    return _items.where((i) => i.sectionId == sectionId).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  /// All items ordered by section sortOrder, then item sortOrder.
  List<RateItem> get orderedItems {
    final result = <RateItem>[];
    final sortedSections = [..._sections]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    for (final sec in sortedSections) {
      result.addAll(itemsForSection(sec.id));
    }
    return result;
  }

  RateSection? sectionById(String id) {
    for (final s in _sections) {
      if (s.id == id) return s;
    }
    return null;
  }

  MonthlyRecord? recordById(String id) {
    for (final r in _records) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<Directory> _dir() async {
    if (testDirectory != null) return testDirectory!;
    return getApplicationDocumentsDirectory();
  }

  String _nextId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}';

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    try {
      final dir = await _dir();
      final catalogFile = File('${dir.path}/rate_list_catalog.json');
      if (await catalogFile.exists()) {
        final raw = await catalogFile.readAsString();
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _sections = (data['sections'] as List<dynamic>? ?? [])
            .map((e) => RateSection.fromJson(e as Map<String, dynamic>))
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        _items = (data['items'] as List<dynamic>? ?? [])
            .map((e) => RateItem.fromJson(e as Map<String, dynamic>))
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      } else {
        _sections = [];
        _items = [];
      }

      final recordsFile = File('${dir.path}/rate_list_records.json');
      if (await recordsFile.exists()) {
        final raw = await recordsFile.readAsString();
        final data = jsonDecode(raw) as List<dynamic>;
        _records = data
            .map((e) => MonthlyRecord.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        _records = [];
      }
    } catch (_) {
      // Keep empty in-memory state if files are unreadable
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _saveCatalog() async {
    final dir = await _dir();
    final file = File('${dir.path}/rate_list_catalog.json');
    final payload = jsonEncode({
      'sections': _sections.map((s) => s.toJson()).toList(),
      'items': _items.map((i) => i.toJson()).toList(),
    });
    await file.writeAsString(payload);
  }

  Future<void> _saveRecords() async {
    final dir = await _dir();
    final file = File('${dir.path}/rate_list_records.json');
    final payload = jsonEncode(_records.map((r) => r.toJson()).toList());
    await file.writeAsString(payload);
  }

  Future<RateSection> addSection(String name) async {
    final trimmed = name.trim();
    final nextOrder = _sections.isEmpty
        ? 0
        : _sections.map((s) => s.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
    final section = RateSection(
      id: _nextId('sec'),
      name: trimmed,
      sortOrder: nextOrder,
    );
    _sections = [..._sections, section];
    await _saveCatalog();
    notifyListeners();
    return section;
  }

  Future<void> renameSection(String sectionId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    _sections = _sections
        .map((s) => s.id == sectionId ? s.copyWith(name: trimmed) : s)
        .toList();
    await _saveCatalog();
    notifyListeners();
  }

  Future<void> deleteSection(String sectionId) async {
    _sections = _sections.where((s) => s.id != sectionId).toList();
    _items = _items.where((i) => i.sectionId != sectionId).toList();
    await _saveCatalog();
    notifyListeners();
  }

  Future<RateItem> addItem({
    required String sectionId,
    required String code,
    required String name,
    required int price,
  }) async {
    final sectionItems = itemsForSection(sectionId);
    final nextOrder = sectionItems.isEmpty
        ? 0
        : sectionItems.map((i) => i.sortOrder).reduce((a, b) => a > b ? a : b) +
            1;
    final item = RateItem(
      id: _nextId('itm'),
      sectionId: sectionId,
      code: code.trim(),
      name: name.trim(),
      price: price < 0 ? 0 : price,
      sortOrder: nextOrder,
    );
    _items = [..._items, item];
    await _saveCatalog();
    notifyListeners();
    return item;
  }

  Future<void> updateItem(RateItem updated) async {
    _items = _items.map((i) => i.id == updated.id ? updated : i).toList();
    await _saveCatalog();
    notifyListeners();
  }

  Future<void> deleteItem(String itemId) async {
    _items = _items.where((i) => i.id != itemId).toList();
    await _saveCatalog();
    notifyListeners();
  }

  Future<({int addedSections, int addedItems})> importRows(
    List<({String sectionName, String code, String name, int price})> rows,
  ) async {
    int addedSections = 0;
    int addedItems = 0;
    int baseMicros = DateTime.now().microsecondsSinceEpoch;

    final sectionByName = <String, RateSection>{
      for (final s in _sections) s.name.trim(): s,
    };

    final newSections = [..._sections];
    final newItems = [..._items];

    int nextSectionOrder = newSections.isEmpty
        ? 0
        : newSections.map((s) => s.sortOrder).reduce((a, b) => a > b ? a : b) +
            1;

    for (final row in rows) {
      final secName = row.sectionName.trim();
      var section = sectionByName[secName];
      if (section == null) {
        section = RateSection(
          id: 'sec_${baseMicros++}',
          name: secName,
          sortOrder: nextSectionOrder++,
        );
        sectionByName[secName] = section;
        newSections.add(section);
        addedSections++;
      }

      final secItems =
          newItems.where((i) => i.sectionId == section!.id).toList();
      final nextItemOrder = secItems.isEmpty
          ? 0
          : secItems.map((i) => i.sortOrder).reduce((a, b) => a > b ? a : b) + 1;

      newItems.add(
        RateItem(
          id: 'itm_${baseMicros++}',
          sectionId: section.id,
          code: row.code.trim(),
          name: row.name.trim(),
          price: row.price < 0 ? 0 : row.price,
          sortOrder: nextItemOrder,
        ),
      );
      addedItems++;
    }

    _sections = newSections;
    _items = newItems;
    await _saveCatalog();
    notifyListeners();
    return (addedSections: addedSections, addedItems: addedItems);
  }

  Future<MonthlyRecord> createMonthlyRecord({
    required String sheetDate,
    required int balance,
    int cashMoney = 0,
  }) async {
    final record = MonthlyRecord(
      id: _nextId('rec'),
      sheetDate: sheetDate,
      balance: balance,
      cashMoney: cashMoney,
      quantities: const {},
      currentIndex: 0,
      isFinalized: false,
      updatedAt: DateTime.now().toIso8601String(),
    );
    _records = [record, ..._records];
    await _saveRecords();
    notifyListeners();
    return record;
  }

  Future<void> updateMonthlyRecord(MonthlyRecord updated) async {
    final withTimestamp = updated.copyWith(
      updatedAt: DateTime.now().toIso8601String(),
    );
    _records = _records
        .map((r) => r.id == withTimestamp.id ? withTimestamp : r)
        .toList();
    await _saveRecords();
    notifyListeners();
  }

  Future<MonthlyRecord?> finalizeMonthlyRecord(String recordId) async {
    final existing = recordById(recordId);
    if (existing == null) return null;

    final finalized = existing.copyWith(
      isFinalized: true,
      updatedAt: DateTime.now().toIso8601String(),
      snapshotSections: [..._sections],
      snapshotItems: [...orderedItems],
    );
    _records =
        _records.map((r) => r.id == recordId ? finalized : r).toList();
    await _saveRecords();
    notifyListeners();
    return finalized;
  }

  Future<void> reopenMonthlyRecord(String recordId) async {
    final existing = recordById(recordId);
    if (existing == null) return;
    final reopened = existing.copyWith(
      isFinalized: false,
      updatedAt: DateTime.now().toIso8601String(),
    );
    _records =
        _records.map((r) => r.id == recordId ? reopened : r).toList();
    await _saveRecords();
    notifyListeners();
  }

  Future<void> deleteMonthlyRecord(String recordId) async {
    _records = _records.where((r) => r.id != recordId).toList();
    await _saveRecords();
    notifyListeners();
  }

  /// Clears in-memory state (useful for testing).
  @visibleForTesting
  void resetForTest() {
    _loaded = false;
    _sections = [];
    _items = [];
    _records = [];
  }
}
