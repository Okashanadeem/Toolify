import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/rate_list_storage.dart';
import '../models/monthly_record.dart';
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
  late TextEditingController _balanceCtrl;
  late TextEditingController _cashCtrl;
  bool _controllersInit = false;

  @override
  void dispose() {
    if (_controllersInit) {
      _balanceCtrl.dispose();
      _cashCtrl.dispose();
    }
    super.dispose();
  }

  void _initControllers(MonthlyRecord record) {
    if (_controllersInit) return;
    _balanceCtrl = TextEditingController(
      text: record.balance > 0 ? '${record.balance}' : '',
    );
    _cashCtrl = TextEditingController(
      text: record.cashMoney > 0 ? '${record.cashMoney}' : '',
    );
    _controllersInit = true;
  }

  String _fmt(int n) => NumberFormat('#,##0', 'en_US').format(n);

  Future<void> _saveMoneyFields(MonthlyRecord record) async {
    final balance = int.tryParse(_balanceCtrl.text.trim()) ?? 0;
    final cash = int.tryParse(_cashCtrl.text.trim()) ?? 0;
    await _store.updateMonthlyRecord(
      record.copyWith(
        balance: balance < 0 ? 0 : balance,
        cashMoney: cash < 0 ? 0 : cash,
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

  Future<void> _saveWork(MonthlyRecord record) async {
    await _saveMoneyFields(record);
    final finalized = await _store.finalizeMonthlyRecord(record.id);
    if (finalized != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Work saved.'),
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
        final stock = record.stockAmount(items);
        final total = record.totalAmount(items);
        final rem = record.remainingBalance(items);
        final hasStarted =
            record.currentIndex > 0 || record.quantities.isNotEmpty;

        final statusLabel = rem > 0
            ? 'To Pay: ${_fmt(rem)}'
            : rem < 0
                ? 'Profit: ${_fmt(rem.abs())}'
                : 'Settled (0)';
        final statusBg = rem > 0
            ? colorScheme.errorContainer
            : rem < 0
                ? Colors.green.shade100
                : colorScheme.primaryContainer;
        final statusFg = rem > 0
            ? colorScheme.onErrorContainer
            : rem < 0
                ? Colors.green.shade900
                : colorScheme.onPrimaryContainer;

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
                        'This will remove this monthly sheet and its entered values.',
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
              // Date Selector
              OutlinedButton.icon(
                onPressed: () => _pickDate(record),
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text('Sheet Date: ${record.sheetDate}'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 14),

              // Summary Card (mobile-optimized, no overflow)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Account Summary',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _balanceCtrl,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => _saveMoneyFields(record),
                        decoration: const InputDecoration(
                          labelText: 'Balance (Required)',
                          hintText: 'Amount to pay vendor',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _cashCtrl,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => _saveMoneyFields(record),
                        decoration: const InputDecoration(
                          labelText: 'Cash Money (Optional)',
                          hintText: '0',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      _SummaryLine(label: 'Stock', value: _fmt(stock)),
                      _SummaryLine(
                        label: 'Cash Money',
                        value: _fmt(record.cashMoney),
                      ),
                      const SizedBox(height: 4),
                      const Divider(height: 1),
                      const SizedBox(height: 4),
                      _SummaryLine(
                        label: 'Total (Stock + Cash Money)',
                        value: _fmt(total),
                        bold: true,
                      ),
                      _SummaryLine(
                        label: 'Balance',
                        value: _fmt(record.balance),
                        bold: true,
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Balance − Total',
                              style: textTheme.labelSmall?.copyWith(
                                color: statusFg.withAlpha(210),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              statusLabel,
                              textAlign: TextAlign.center,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: statusFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Primary Action: Start / Continue -> opens List View page
              FilledButton.icon(
                onPressed: items.isEmpty
                    ? null
                    : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RateListViewPage(recordId: record.id),
                          ),
                        );
                      },
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(hasStarted ? 'Continue' : 'Start'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 10),

              // Single Save Button
              FilledButton.tonalIcon(
                onPressed: () => _saveWork(record),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Save Work'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
              const SizedBox(height: 10),

              // Summary & PDF Button
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MonthSummaryPage(recordId: record.id),
                    ),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('View Summary / Generate PDF'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
