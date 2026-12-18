import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../data/pdf_service.dart';
import '../data/rate_list_storage.dart';
import 'month_sheet_home_page.dart';

class MonthSummaryPage extends StatefulWidget {
  const MonthSummaryPage({super.key, required this.recordId});

  final String recordId;

  @override
  State<MonthSummaryPage> createState() => _MonthSummaryPageState();
}

class _MonthSummaryPageState extends State<MonthSummaryPage> {
  final RateListStore _store = RateListStore.instance;
  bool _generatingPdf = false;

  String _fmt(int n) => NumberFormat('#,##0', 'en_US').format(n);

  Future<void> _downloadOrSharePdf() async {
    final record = _store.recordById(widget.recordId);
    if (record == null) return;

    final sections = record.snapshotSections ?? _store.sections;
    final items = record.snapshotItems ?? _store.orderedItems;

    setState(() => _generatingPdf = true);
    try {
      final file = await PdfService.savePdfToTemp(
        record: record,
        sections: sections,
        items: items,
      );
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'Rate List ${record.sheetDate}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not create PDF: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _generatingPdf = false);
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
            appBar: AppBar(title: const Text('Monthly Summary')),
            body: const Center(child: Text('Record not found.')),
          );
        }

        final sections = [...(record.snapshotSections ?? _store.sections)]
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        final items = record.snapshotItems ?? _store.orderedItems;

        final stock = record.stockAmount(items);
        final total = record.totalAmount(items);
        final rem = record.remainingBalance(items);

        final verdictText = rem > 0
            ? 'To Pay: ${_fmt(rem)}'
            : rem < 0
                ? 'Profit: ${_fmt(rem.abs())}'
                : 'Settled (0)';
        final verdictBg = rem > 0
            ? colorScheme.errorContainer
            : rem < 0
                ? Colors.green.shade100
                : colorScheme.primaryContainer;
        final verdictFg = rem > 0
            ? colorScheme.onErrorContainer
            : rem < 0
                ? Colors.green.shade900
                : colorScheme.onPrimaryContainer;

        return Scaffold(
          appBar: AppBar(
            title: Text('Summary · ${record.sheetDate}'),
            actions: [
              if (record.isFinalized)
                IconButton(
                  tooltip: 'Reopen & Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    await _store.reopenMonthlyRecord(record.id);
                    if (context.mounted) {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              MonthSheetHomePage(recordId: record.id),
                        ),
                      );
                    }
                  },
                ),
              IconButton(
                tooltip: 'Delete Record',
                icon: Icon(Icons.delete_outline, color: colorScheme.error),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Monthly Record?'),
                      content: const Text(
                        'This will permanently remove this saved monthly record.',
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
              // Single Download / Share PDF Button
              FilledButton.icon(
                onPressed: _generatingPdf ? null : _downloadOrSharePdf,
                icon: _generatingPdf
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_rounded),
                label: Text(
                  _generatingPdf ? 'Preparing PDF…' : 'Download / Share PDF',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 18),

              // Section-wise Summary
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colorScheme.inverseSurface,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Section-wise Summary',
                        style: textTheme.titleSmall?.copyWith(
                          color: colorScheme.onInverseSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    for (var i = 0; i < sections.length; i++)
                      Builder(
                        builder: (context) {
                          final sec = sections[i];
                          final secItems = items
                              .where((it) => it.sectionId == sec.id)
                              .toList();
                          int sq = 0;
                          int sa = 0;
                          for (final it in secItems) {
                            final q = record.quantities[it.id] ?? 0;
                            sq += q;
                            if (it.price > 0 && q > 0) {
                              sa += q * it.price;
                            }
                          }
                          return ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 13,
                              child: Text(
                                '${i + 1}',
                                style: textTheme.labelSmall,
                              ),
                            ),
                            title: Text(
                              sec.name,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text('Available: ${_fmt(sq)}'),
                            trailing: Text(
                              _fmt(sa),
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Total Stock',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            _fmt(stock),
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Account Summary (Exact English keywords, no Urdu on UI)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colorScheme.inverseSurface,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Summary',
                        style: textTheme.titleSmall?.copyWith(
                          color: colorScheme.onInverseSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _SummaryRow('Stock', _fmt(stock)),
                    _SummaryRow('Cash Money', _fmt(record.cashMoney)),
                    const Divider(height: 1),
                    _SummaryRow('Total', _fmt(total), bold: true),
                    _SummaryRow('Balance', _fmt(record.balance), bold: true),
                    const Divider(height: 1),
                    _SummaryRow(
                      'Remaining (Balance − Total)',
                      _fmt(rem.abs()),
                      bold: true,
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: verdictBg,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(16),
                        ),
                      ),
                      child: Text(
                        verdictText,
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: verdictFg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: bold
                  ? textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)
                  : textTheme.bodyMedium,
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
