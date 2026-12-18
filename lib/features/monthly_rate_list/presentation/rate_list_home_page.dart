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
            'Your catalog is currently empty. Add items or upload a CSV first before creating a monthly rate list.',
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
    final budgetCtrl = TextEditingController();
    final cashCtrl = TextEditingController();
    final borrowedCtrl = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
          return AlertDialog(
            title: const Text('New Monthly Rate List'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: budgetCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: "This Month's Budget (Total Balance)",
                      hintText: 'e.g. 50000',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: cashCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Cash Available (Optional)',
                      hintText: '0',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: borrowedCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Borrowed / Qarz (Optional)',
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
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );

    if (created == true) {
      final budget = int.tryParse(budgetCtrl.text.trim()) ?? 0;
      final cash = int.tryParse(cashCtrl.text.trim()) ?? 0;
      final borrowed = int.tryParse(borrowedCtrl.text.trim()) ?? 0;
      final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);

      final record = await _store.createMonthlyRecord(
        sheetDate: dateStr,
        budget: budget < 0 ? 0 : budget,
        cashAvailable: cash < 0 ? 0 : cash,
        borrowed: borrowed < 0 ? 0 : borrowed,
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

    budgetCtrl.dispose();
    cashCtrl.dispose();
    borrowedCtrl.dispose();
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
        final activeDraft = _store.activeDraft;
        final savedRecords = _store.savedRecords;
        final catalogItems = _store.orderedItems;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 1. Items Catalog Summary Card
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
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: colorScheme.primary.withAlpha(64),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.inventory_2_outlined,
                          color: colorScheme.onPrimary,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Items Catalog',
                              style: textTheme.labelLarge?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$totalItems ${totalItems == 1 ? 'Item' : 'Items'}  •  $totalSections ${totalSections == 1 ? 'Section' : 'Sections'}',
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tap to add, edit, delete or bulk upload CSV',
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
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
                ),
              ),
            ),

            const SizedBox(height: 24),

            // 2. Rate List Counter Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'RATE LIST COUNTER',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                if (activeDraft == null)
                  FilledButton.icon(
                    onPressed: _showCreateMonthDialog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New Month'),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Current Month Sheet (Active Draft)
            if (activeDraft != null)
              _CurrentMonthCard(
                record: activeDraft,
                units: activeDraft.totalUnits(catalogItems),
                grandTotal: activeDraft.grandTotal(catalogItems),
                remaining: activeDraft.remaining(catalogItems),
                fmt: _fmt,
                dateLabel: _formatDateLabel(activeDraft.sheetDate),
                onOpen: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          MonthSheetHomePage(recordId: activeDraft.id),
                    ),
                  );
                },
              )
            else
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
                      'No active month sheet',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Create a new monthly rate list, set your budget, and count items one by one or in list view.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _showCreateMonthDialog,
                      icon: const Icon(Icons.playlist_add),
                      label: const Text('Create Monthly Rate List'),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 24),

            // Saved Lists per Month
            Text(
              'SAVED MONTHLY LISTS (${savedRecords.length})',
              style: textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),

            if (savedRecords.isEmpty)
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
                  'Saved monthly lists will appear here once you complete and save a month.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final rec in savedRecords)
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
          ],
        );
      },
    );
  }
}

class _CurrentMonthCard extends StatelessWidget {
  const _CurrentMonthCard({
    required this.record,
    required this.units,
    required this.grandTotal,
    required this.remaining,
    required this.fmt,
    required this.dateLabel,
    required this.onOpen,
  });

  final MonthlyRecord record;
  final int units;
  final int grandTotal;
  final int remaining;
  final String Function(int) fmt;
  final String dateLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isNegative = remaining < 0;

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
                      'CURRENT MONTH SHEET',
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricBlock(
                      label: 'Units Sold',
                      value: fmt(units),
                    ),
                  ),
                  Expanded(
                    child: _MetricBlock(
                      label: 'Grand Total',
                      value: fmt(grandTotal),
                    ),
                  ),
                  Expanded(
                    child: _MetricBlock(
                      label: 'Remaining',
                      value:
                          '${remaining > 0 ? '▲ ' : remaining < 0 ? '▼ ' : '= '}${fmt(remaining.abs())}',
                      valueColor:
                          isNegative ? colorScheme.error : colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  record.currentIndex > 0 || record.quantities.isNotEmpty
                      ? 'Continue Current Sheet'
                      : 'Open Current Sheet',
                ),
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
    final units = record.totalUnits(items);
    final total = record.grandTotal(items);
    final rem = record.remaining(items);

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
                      'Units: ${fmt(units)}  •  Total: ${fmt(total)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${rem > 0 ? '▲ ' : rem < 0 ? '▼ ' : '= '}${fmt(rem.abs())}',
                    style: textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: rem < 0 ? colorScheme.error : colorScheme.primary,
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
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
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
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
