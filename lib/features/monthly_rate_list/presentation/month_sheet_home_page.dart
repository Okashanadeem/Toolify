import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/rate_list_storage.dart';
import '../models/monthly_record.dart';
import 'counter_wizard_page.dart';
import 'month_summary_page.dart';
import 'rate_list_view_page.dart';

class MonthSheetHomePage extends StatefulWidget {
  const MonthSheetHomePage({super.key, required this.recordId});

  final String recordId;

  @override
  State<MonthSheetHomePage> createState() => _MonthSheetHomePageState();
}

class _MonthSheetHomePageState extends State<MonthSheetHomePage> {
  final RateListStore _store = RateListStore.instance;
  late TextEditingController _budgetCtrl;
  late TextEditingController _cashCtrl;
  late TextEditingController _borrowedCtrl;
  bool _controllersInit = false;

  @override
  void dispose() {
    if (_controllersInit) {
      _budgetCtrl.dispose();
      _cashCtrl.dispose();
      _borrowedCtrl.dispose();
    }
    super.dispose();
  }

  void _initControllers(MonthlyRecord record) {
    if (_controllersInit) return;
    _budgetCtrl = TextEditingController(
      text: record.budget > 0 ? '${record.budget}' : '',
    );
    _cashCtrl = TextEditingController(
      text: record.cashAvailable > 0 ? '${record.cashAvailable}' : '',
    );
    _borrowedCtrl = TextEditingController(
      text: record.borrowed > 0 ? '${record.borrowed}' : '',
    );
    _controllersInit = true;
  }

  String _fmt(int n) => NumberFormat('#,##0', 'en_US').format(n);

  Future<void> _saveMoneyFields(MonthlyRecord record) async {
    final budget = int.tryParse(_budgetCtrl.text.trim()) ?? 0;
    final cash = int.tryParse(_cashCtrl.text.trim()) ?? 0;
    final borrowed = int.tryParse(_borrowedCtrl.text.trim()) ?? 0;
    await _store.updateMonthlyRecord(
      record.copyWith(
        budget: budget < 0 ? 0 : budget,
        cashAvailable: cash < 0 ? 0 : cash,
        borrowed: borrowed < 0 ? 0 : borrowed,
      ),
    );
  }

  Future<void> _pickDate(MonthlyRecord record) async {
    final initial =
        DateTime.tryParse('${record.sheetDate}T00:00:00') ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      await _store.updateMonthlyRecord(
        record.copyWith(sheetDate: DateFormat('yyyy-MM-dd').format(picked)),
      );
    }
  }

  Future<void> _finalizeMonth(MonthlyRecord record) async {
    await _saveMoneyFields(record);
    final finalized = await _store.finalizeMonthlyRecord(record.id);
    if (finalized != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monthly list saved to history.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => MonthSummaryPage(recordId: finalized.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final record = _store.recordById(widget.recordId);
        if (record == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Monthly Sheet')),
            body: const Center(child: Text('Record not found.')),
          );
        }
        _initControllers(record);

        final items = _store.orderedItems;
        final units = record.totalUnits(items);
        final booksTotal = record.grandTotal(items);
        final rem = record.remaining(items);
        final hasStarted =
            record.currentIndex > 0 || record.quantities.isNotEmpty;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Monthly Sheet'),
            actions: [
              IconButton(
                tooltip: 'Delete Sheet',
                icon: Icon(Icons.delete_outline, color: colorScheme.error),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Monthly Sheet?'),
                      content: const Text(
                        'This will remove this month sheet and its entered quantities.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await _store.deleteMonthlyRecord(record.id);
                    if (context.mounted) Navigator.pop(context);
                  }
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Date & Summary Header
              OutlinedButton.icon(
                onPressed: () => _pickDate(record),
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text('Sheet Date: ${record.sheetDate} (Tap to change)'),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: 'Units Sold',
                      value: _fmt(units),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      label: 'Books / Items Total',
                      value: _fmt(booksTotal),
                      highlight: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Budget & Balance Reconciliation
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Budget & Account Summary',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _budgetCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => _saveMoneyFields(record),
                        decoration: const InputDecoration(
                          labelText: 'Total balance (budget)',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _cashCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => _saveMoneyFields(record),
                              decoration: const InputDecoration(
                                labelText: 'Cash available',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _borrowedCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => _saveMoneyFields(record),
                              decoration: const InputDecoration(
                                labelText: 'Borrowed (qarz)',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Remaining = budget − (books + qarz + cash)',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            '${rem > 0 ? '▲ Above ' : rem < 0 ? '▼ Below ' : '= '}${_fmt(rem.abs())}',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: rem < 0
                                  ? colorScheme.error
                                  : colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Counter & List Mode Actions
              FilledButton.icon(
                onPressed: items.isEmpty
                    ? null
                    : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CounterWizardPage(
                              recordId: record.id,
                              startIndex: hasStarted ? record.currentIndex : 0,
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  hasStarted
                      ? 'Continue from where I left (${record.currentIndex + 1} / ${items.length})'
                      : 'Start Counter (One by One)',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 10),

              if (hasStarted) ...[
                OutlinedButton.icon(
                  onPressed: items.isEmpty
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CounterWizardPage(
                                recordId: record.id,
                                startIndex: 0,
                              ),
                            ),
                          );
                        },
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Start from the beginning'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RateListViewPage(recordId: record.id),
                    ),
                  );
                },
                icon: const Icon(Icons.view_list_outlined),
                label: const Text('View as List'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () async {
                        await _saveMoneyFields(record);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Progress saved for later.'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.bookmark_border),
                      label: const Text('Save for Later'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _finalizeMonth(record),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Finish & Save'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MonthSummaryPage(recordId: record.id),
                    ),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Preview Summary & Download PDF'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlight
            ? colorScheme.primaryContainer.withAlpha(110)
            : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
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
          const SizedBox(height: 4),
          Text(
            value,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: highlight ? colorScheme.primary : null,
            ),
          ),
        ],
      ),
    );
  }
}
