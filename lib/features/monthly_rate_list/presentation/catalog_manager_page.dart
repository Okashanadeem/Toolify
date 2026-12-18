import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../data/csv_service.dart';
import '../data/rate_list_storage.dart';
import '../models/rate_item.dart';
import '../models/rate_section.dart';

class CatalogManagerPage extends StatefulWidget {
  const CatalogManagerPage({super.key});

  @override
  State<CatalogManagerPage> createState() => _CatalogManagerPageState();
}

class _CatalogManagerPageState extends State<CatalogManagerPage> {
  final RateListStore _store = RateListStore.instance;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmt(int n) => NumberFormat('#,##0', 'en_US').format(n);

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _showSectionDialog({RateSection? existing}) async {
    final ctrl = TextEditingController(text: existing?.name ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Section' : 'Edit Section Name'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Section Name',
            hintText: 'e.g. نصاب برائے شعبہ روضہ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    final name = ctrl.text.trim();
    ctrl.dispose();
    if (saved == true && name.isNotEmpty) {
      if (existing == null) {
        await _store.addSection(name);
      } else {
        await _store.renameSection(existing.id, name);
      }
    }
  }

  Future<void> _confirmDeleteSection(RateSection section) async {
    final count = _store.itemsForSection(section.id).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Section?'),
        content: Text(
          'Delete "${section.name}" and its $count ${count == 1 ? 'item' : 'items'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _store.deleteSection(section.id);
    }
  }

  Future<void> _showItemDialog({
    required String sectionId,
    RateItem? existing,
  }) async {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? '${existing.price}' : '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Item' : 'Edit Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Code (Optional)',
                  hintText: 'e.g. 002 or 058-A',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Item Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Price (0 = Not printed)',
                  hintText: '0',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    final name = nameCtrl.text.trim();
    final code = codeCtrl.text.trim();
    final price = int.tryParse(priceCtrl.text.trim()) ?? 0;
    codeCtrl.dispose();
    nameCtrl.dispose();
    priceCtrl.dispose();

    if (saved == true && name.isNotEmpty) {
      if (existing == null) {
        await _store.addItem(
          sectionId: sectionId,
          code: code,
          name: name,
          price: price,
        );
      } else {
        await _store.updateItem(
          existing.copyWith(code: code, name: name, price: price < 0 ? 0 : price),
        );
      }
    }
  }

  static const String _xlsxMime =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  Future<void> _downloadDemoExcel({RateSection? section}) async {
    final bytes = CsvService.generateDemoXlsxBytes(sectionName: section?.name);
    final fileName = section != null
        ? 'demo_section_items.xlsx'
        : 'demo_rate_list.xlsx';
    final file = await CsvService.writeTempBytesFile(fileName, bytes);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: _xlsxMime)],
      subject: fileName,
    );
  }

  Future<void> _exportCurrentExcel({RateSection? onlySection}) async {
    if (_store.items.isEmpty) {
      _showSnack('No items to export.');
      return;
    }
    final bytes = CsvService.exportCatalogXlsxBytes(
      sections: _store.sections,
      items: _store.items,
      onlySectionId: onlySection?.id,
    );
    final fileName = onlySection != null
        ? 'section_items.xlsx'
        : 'current_rate_list_items.xlsx';
    final file = await CsvService.writeTempBytesFile(fileName, bytes);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: _xlsxMime)],
      subject: fileName,
    );
  }

  Future<void> _exportCurrentCsv({RateSection? onlySection}) async {
    if (_store.items.isEmpty) {
      _showSnack('No items to export.');
      return;
    }
    final csv = CsvService.exportCatalogCsv(
      sections: _store.sections,
      items: _store.items,
      onlySectionId: onlySection?.id,
    );
    final fileName = onlySection != null
        ? 'section_items.csv'
        : 'current_rate_list_items.csv';
    final file = await CsvService.writeTempCsvFile(fileName, csv);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      subject: fileName,
    );
  }

  Future<void> _uploadBulkFile({RateSection? targetSection}) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'csv', 'txt'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final picked = result.files.first;
    final ext = (picked.extension ?? '').toLowerCase();
    final isXlsx = ext == 'xlsx' || picked.name.toLowerCase().endsWith('.xlsx');

    final CsvImportPreview preview;
    if (isXlsx) {
      final bytes = picked.bytes ??
          (picked.path != null
              ? await File(picked.path!).readAsBytes()
              : null);
      if (bytes == null) {
        _showSnack('Could not read selected Excel file.');
        return;
      }
      preview = CsvService.parseAndValidateXlsx(
        bytes: bytes,
        existingSections: _store.sections,
        targetSectionName: targetSection?.name,
      );
    } else {
      String rawCsv;
      if (picked.bytes != null) {
        rawCsv = utf8.decode(picked.bytes!, allowMalformed: true);
      } else if (picked.path != null) {
        rawCsv = await File(picked.path!).readAsString();
      } else {
        _showSnack('Could not read selected file.');
        return;
      }
      preview = CsvService.parseAndValidate(
        rawCsv: rawCsv,
        existingSections: _store.sections,
        targetSectionName: targetSection?.name,
      );
    }

    if (!mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          targetSection != null
              ? 'Import into "${targetSection.name}"'
              : 'Import Preview',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Valid items found: ${preview.rows.length}'),
              if (preview.newSectionNames.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'New sections to create: ${preview.newSectionNames.length}',
                  ),
                ),
              if (preview.hasErrors) ...[
                const SizedBox(height: 12),
                Text(
                  'Errors (${preview.errors.length}):',
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                for (final err in preview.errors.take(6))
                  Text(
                    '• $err',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          if (preview.rows.isNotEmpty)
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Import ${preview.rows.length} Items'),
            ),
        ],
      ),
    );

    if (confirm == true && preview.rows.isNotEmpty) {
      final res = await _store.importRows(preview.rows);
      _showSnack(
        'Imported ${res.addedItems} items (${res.addedSections} new sections).',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Items Catalog'),
        actions: [
          IconButton(
            tooltip: 'Add Section',
            onPressed: () => _showSectionDialog(),
            icon: const Icon(Icons.create_new_folder_outlined),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final q = _query.trim().toLowerCase();
          final sections = [..._store.sections]
            ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

          return Column(
            children: [
              // Search & CSV Action Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Search items, codes, or sections…',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => _showSectionDialog(),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add Section'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            onPressed: () => _uploadBulkFile(),
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: const Text('Bulk Upload (Excel/CSV)'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: _store.items.isEmpty
                                ? null
                                : () => _exportCurrentExcel(),
                            icon: const Icon(Icons.download, size: 18),
                            label: const Text('Export Excel'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: _store.items.isEmpty
                                ? null
                                : () => _exportCurrentCsv(),
                            icon: const Icon(Icons.table_rows_outlined,
                                size: 18),
                            label: const Text('Export CSV'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _downloadDemoExcel(),
                            icon: const Icon(Icons.description_outlined,
                                size: 18),
                            label: const Text('Demo Excel'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Catalog List
              Expanded(
                child: sections.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 54,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No Sections or Items Yet',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tap "Add Section" to create items manually, or "Bulk Upload (Excel/CSV)" to import from Excel or CSV.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: sections.length,
                        itemBuilder: (context, index) {
                          final sec = sections[index];
                          final allSecItems = _store.itemsForSection(sec.id);
                          final sectionMatches =
                              q.isEmpty || sec.name.toLowerCase().contains(q);
                          final filteredItems = sectionMatches
                              ? allSecItems
                              : allSecItems
                                  .where(
                                    (i) =>
                                        i.name.toLowerCase().contains(q) ||
                                        i.code.toLowerCase().contains(q),
                                  )
                                  .toList();

                          if (q.isNotEmpty &&
                              !sectionMatches &&
                              filteredItems.isEmpty) {
                            return const SizedBox.shrink();
                          }

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.fromLTRB(
                                      14, 10, 6, 10),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHighest
                                        .withAlpha(140),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(16),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              sec.name,
                                              style: textTheme.titleMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              '${allSecItems.length} ${allSecItems.length == 1 ? 'item' : 'items'}',
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Add Item',
                                        icon: const Icon(Icons.add_circle_outline),
                                        onPressed: () =>
                                            _showItemDialog(sectionId: sec.id),
                                      ),
                                      PopupMenuButton<String>(
                                        onSelected: (action) {
                                          switch (action) {
                                            case 'rename':
                                              _showSectionDialog(existing: sec);
                                            case 'upload_file':
                                              _uploadBulkFile(
                                                  targetSection: sec);
                                            case 'demo_excel':
                                              _downloadDemoExcel(section: sec);
                                            case 'export_excel':
                                              _exportCurrentExcel(
                                                  onlySection: sec);
                                            case 'export_csv':
                                              _exportCurrentCsv(
                                                  onlySection: sec);
                                            case 'delete':
                                              _confirmDeleteSection(sec);
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(
                                            value: 'rename',
                                            child: Text('Edit Section Name'),
                                          ),
                                          PopupMenuItem(
                                            value: 'upload_file',
                                            child: Text(
                                                'Upload Section (Excel/CSV)'),
                                          ),
                                          PopupMenuItem(
                                            value: 'demo_excel',
                                            child: Text('Demo Section Excel'),
                                          ),
                                          PopupMenuItem(
                                            value: 'export_excel',
                                            child: Text('Export Section Excel'),
                                          ),
                                          PopupMenuItem(
                                            value: 'export_csv',
                                            child: Text('Export Section CSV'),
                                          ),
                                          PopupMenuDivider(),
                                          PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Delete Section'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (filteredItems.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Text(
                                      'No items in this section yet.',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  )
                                else
                                  for (final item in filteredItems)
                                    ListTile(
                                      dense: true,
                                      leading: Container(
                                        constraints:
                                            const BoxConstraints(minWidth: 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme
                                              .surfaceContainerHighest,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          item.code.isEmpty ? '—' : item.code,
                                          textAlign: TextAlign.center,
                                          style: textTheme.labelMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      title: Text(
                                        item.name,
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: Text(
                                        item.price > 0
                                            ? 'Price: ${_fmt(item.price)}'
                                            : 'Price: Not printed',
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(
                                                Icons.edit_outlined,
                                                size: 20),
                                            onPressed: () => _showItemDialog(
                                              sectionId: sec.id,
                                              existing: item,
                                            ),
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              Icons.delete_outline,
                                              size: 20,
                                              color: colorScheme.error,
                                            ),
                                            onPressed: () =>
                                                _store.deleteItem(item.id),
                                          ),
                                        ],
                                      ),
                                    ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
