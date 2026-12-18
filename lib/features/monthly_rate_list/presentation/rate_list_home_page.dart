import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/rate_list_storage.dart';
import '../models/monthly_record.dart';
import 'catalog_manager_page.dart';
import 'month_sheet_home_page.dart';
import 'month_summary_page.dart';

class RateListHomePage extends StatefulWidget {
  const RateListHomePage({super.key});

  @override
  State<RateListHomePage> createState() => _RateListHomePageState();
}

class _RateListHomePageState extends State<RateListHomePage> {
  final RateListStore _store = RateListStore.instance;
  bool _onlyThisMonth = false;

  @override
  void initState() {
    super.initState();
    _store.load();
  }

  String _fmt(int n) => NumberFormat('#,##0', 'en_US').format(n);

  String _formatDateLabel(String isoDate) {
    final dt = DateTime.tryParse('${isoDate}T00:00:00');
    if (dt == null) return isoDate;
    return DateFormat('dd MMM yyyy').format(dt);
  }

  Future<void> _showCreateMonthDialog() async {
    if (_store.items.isEmpty) {
      final goToCatalog = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('No Items in Catalog'),
          content: const Text(
            'Your catalog is currently empty. Add items or upload an Excel/CSV file first before creating a monthly rate list.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Open Catalog'),
            ),
          ],
        ),
      );
      if (goToCatalog == true && mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CatalogManagerPage()),
        );
      }
      return;
    }

    var selectedDate = DateTime.now();
    final balanceCtrl = TextEditingController();
    final cashCtrl = TextEditingController();
    String? balanceError;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
          return AlertDialog(
            title: const Text('New Monthly Sheet'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: balanceCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (balanceError != null) {
                        setDialogState(() => balanceError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Balance (Required)',
                      hintText: 'Amount to pay vendor, e.g. 50000',
                      errorText: balanceError,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setDialogState(() => selectedDate = picked);
                      }
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text('Sheet Date: $dateStr'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: cashCtrl,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Cash Money (Optional)',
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
                onPressed: () {
                  final rawBalance = balanceCtrl.text.trim();
                  final parsed = int.tryParse(rawBalance);
                  if (rawBalance.isEmpty || parsed == null || parsed < 0) {
                    setDialogState(
                      () => balanceError = 'Please enter a valid balance',
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );

    if (created == true) {
      final balance = int.tryParse(balanceCtrl.text.trim()) ?? 0;
      final cash = int.tryParse(cashCtrl.text.trim()) ?? 0;
      final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);

      final record = await _store.createMonthlyRecord(
        sheetDate: dateStr,
        balance: balance < 0 ? 0 : balance,
        cashMoney: cash < 0 ? 0 : cash,
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MonthSheetHomePage(recordId: record.id),
          ),
        );
      }
    }

    balanceCtrl.dispose();
    cashCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        if (!_store.isLoaded) {
          return const Center(child: CircularProgressIndicator());
        }

        final totalItems = _store.items.length;
        final totalSections = _store.sections.length;
        final catalogItems = _store.orderedItems;
        final currentMonthPrefix = DateFormat('yyyy-MM').format(DateTime.now());
        final allSorted = _store.allRecordsSorted;
        final thisMonthRecords = allSorted
            .where((r) => r.sheetDate.startsWith(currentMonthPrefix))
            .toList();
        final olderRecords = allSorted
            .where((r) => !r.sheetDate.startsWith(currentMonthPrefix))
            .toList();

        final visibleDrafts = _onlyThisMonth
            ? thisMonthRecords.where((r) => !r.isFinalized).toList()
            : allSorted.where((r) => !r.isFinalized).toList();
        final visibleSaved = _onlyThisMonth
            ? thisMonthRecords.where((r) => r.isFinalized).toList()
            : allSorted.where((r) => r.isFinalized).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 1. Items Catalog Card (mobile-first, clean layout)
            Material(
              color: colorScheme.primaryContainer.withAlpha(115),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CatalogManagerPage(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: colorScheme.primary.withAlpha(64),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.inventory_2_outlined,
                              color: colorScheme.onPrimary,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Items Catalog',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Add, edit or upload Excel/CSV',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _CatalogStatPill(
                              label: 'Items',
                              value: _fmt(totalItems),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CatalogStatPill(
                              label: 'Sections',
                              value: _fmt(totalSections),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 22),

            // 2. Reports Header (New Report button always visible!)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'MONTHLY SHEETS',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                FilledButton.icon(
                  onPressed: _showCreateMonthDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New Report'),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Filter chips: This Month / All (sorted date-wise descending)
            Row(
              children: [
                FilterChip(
                  label: Text('This Month (${thisMonthRecords.length})'),
                  selected: _onlyThisMonth,
                  onSelected: (_) => setState(() => _onlyThisMonth = true),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text('All (${allSorted.length})'),
                  selected: !_onlyThisMonth,
                  onSelected: (_) => setState(() => _onlyThisMonth = false),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (allSorted.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withAlpha(153),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'No reports yet',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Create a new report, enter your vendor balance, and calculate available stock.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _showCreateMonthDialog,
                      icon: const Icon(Icons.playlist_add),
                      label: const Text('Create New Report'),
                    ),
                  ],
                ),
              )
            else if (_onlyThisMonth && thisMonthRecords.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withAlpha(128),
                  ),
                ),
                child: Text(
                  'No reports for this month yet. Tap "New Report" above to create one.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else ...[
              // This Month section (shown first when in "All" mode too)
              if (_onlyThisMonth) ...[
                for (final rec in visibleDrafts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _CurrentMonthCard(
                      record: rec,
                      stock: rec.stockAmount(catalogItems),
                      balance: rec.balance,
                      remaining: rec.remainingBalance(catalogItems),
                      fmt: _fmt,
                      dateLabel: _formatDateLabel(rec.sheetDate),
                      onOpen: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                MonthSheetHomePage(recordId: rec.id),
                          ),
                        );
                      },
                    ),
                  ),
                for (final rec in visibleSaved)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SavedMonthTile(
                      record: rec,
                      dateLabel: _formatDateLabel(rec.sheetDate),
                      fmt: _fmt,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MonthSummaryPage(recordId: rec.id),
                          ),
                        );
                      },
                    ),
                  ),
              ] else ...[
                if (thisMonthRecords.isNotEmpty) ...[
                  Text(
                    'THIS MONTH (${thisMonthRecords.length})',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final rec in thisMonthRecords)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: rec.isFinalized
                          ? _SavedMonthTile(
                              record: rec,
                              dateLabel: _formatDateLabel(rec.sheetDate),
                              fmt: _fmt,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        MonthSummaryPage(recordId: rec.id),
                                  ),
                                );
                              },
                            )
                          : _CurrentMonthCard(
                              record: rec,
                              stock: rec.stockAmount(catalogItems),
                              balance: rec.balance,
                              remaining: rec.remainingBalance(catalogItems),
                              fmt: _fmt,
                              dateLabel: _formatDateLabel(rec.sheetDate),
                              onOpen: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        MonthSheetHomePage(recordId: rec.id),
                                  ),
                                );
                              },
                            ),
                    ),
                  const SizedBox(height: 12),
                ],
                if (olderRecords.isNotEmpty) ...[
                  Text(
                    'ALL PREVIOUS DATES (${olderRecords.length})',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final rec in olderRecords)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: rec.isFinalized
                          ? _SavedMonthTile(
                              record: rec,
                              dateLabel: _formatDateLabel(rec.sheetDate),
                              fmt: _fmt,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        MonthSummaryPage(recordId: rec.id),
                                  ),
                                );
                              },
                            )
                          : _CurrentMonthCard(
                              record: rec,
                              stock: rec.stockAmount(catalogItems),
                              balance: rec.balance,
                              remaining: rec.remainingBalance(catalogItems),
                              fmt: _fmt,
                              dateLabel: _formatDateLabel(rec.sheetDate),
                              onOpen: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        MonthSheetHomePage(recordId: rec.id),
                                  ),
                                );
                              },
                            ),
                    ),
                ],
              ],
            ],
          ],
        );
      },
    );
  }
}

class _CatalogStatPill extends StatelessWidget {
  const _CatalogStatPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surface.withAlpha(200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentMonthCard extends StatelessWidget {
  const _CurrentMonthCard({
    required this.record,
    required this.stock,
    required this.balance,
    required this.remaining,
    required this.fmt,
    required this.dateLabel,
    required this.onOpen,
  });

  final MonthlyRecord record;
  final int stock;
  final int balance;
  final int remaining;
  final String Function(int) fmt;
  final String dateLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasWork = record.currentIndex > 0 || record.quantities.isNotEmpty;

    final statusLabel = remaining > 0
        ? 'To Pay: ${fmt(remaining)}'
        : remaining < 0
            ? 'Profit: ${fmt(remaining.abs())}'
            : 'Settled (0)';
    final statusColor = remaining > 0
        ? colorScheme.error
        : remaining < 0
            ? Colors.green.shade700
            : colorScheme.primary;

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colorScheme.primary, width: 1.4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'CURRENT MONTH',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    dateLabel,
                    style: textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _MetricBlock(
                      label: 'Stock',
                      value: fmt(stock),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricBlock(
                      label: 'Balance',
                      value: fmt(balance),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: statusColor.withAlpha(24),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusLabel,
                  textAlign: TextAlign.center,
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(hasWork ? 'Continue' : 'Start'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedMonthTile extends StatelessWidget {
  const _SavedMonthTile({
    required this.record,
    required this.dateLabel,
    required this.fmt,
    required this.onTap,
  });

  final MonthlyRecord record;
  final String dateLabel;
  final String Function(int) fmt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final items = record.snapshotItems ?? const [];
    final stock = record.stockAmount(items);
    final rem = record.remainingBalance(items);

    final statusLabel = rem > 0
        ? 'To Pay ${fmt(rem)}'
        : rem < 0
            ? 'Profit ${fmt(rem.abs())}'
            : 'Settled';
    final statusColor = rem > 0
        ? colorScheme.error
        : rem < 0
            ? Colors.green.shade700
            : colorScheme.primary;

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colorScheme.outlineVariant.withAlpha(140),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.calendar_month_outlined,
                  color: colorScheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateLabel,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Stock: ${fmt(stock)}  •  Balance: ${fmt(record.balance)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    statusLabel,
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                  Text(
                    'Summary & PDF',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withAlpha(110),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
