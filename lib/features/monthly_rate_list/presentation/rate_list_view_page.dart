import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/rate_list_storage.dart';
import '../models/monthly_record.dart';
import '../models/rate_item.dart';
import 'counter_wizard_page.dart';
import 'month_summary_page.dart';

class RateListViewPage extends StatefulWidget {
  const RateListViewPage({super.key, required this.recordId});

  final String recordId;

  @override
  State<RateListViewPage> createState() => _RateListViewPageState();
}

class _RateListViewPageState extends State<RateListViewPage> {
  final RateListStore _store = RateListStore.instance;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmt(int n) => NumberFormat('#,##0', 'en_US').format(n);

  Future<void> _updateQty(
    MonthlyRecord record,
    RateItem item,
    int qty,
  ) async {
    final clamped = qty.clamp(0, 99999);
    final updated = Map<String, int>.from(record.quantities);
    if (clamped > 0) {
      updated[item.id] = clamped;
    } else {
      updated.remove(item.id);
    }
    await _store.updateMonthlyRecord(record.copyWith(quantities: updated));
  }

  Future<void> _finishAndSave(MonthlyRecord record) async {
    final finalized = await _store.finalizeMonthlyRecord(record.id);
    if (finalized != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monthly list saved!'),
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
            appBar: AppBar(title: const Text('Rate List')),
            body: const Center(child: Text('Record not found.')),
          );
        }

        final sections = [..._store.sections]
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        final allItems = _store.orderedItems;
        final units = record.totalUnits(allItems);
        final grandTotal = record.grandTotal(allItems);
        final rem = record.remaining(allItems);
        final q = _query.trim().toLowerCase();

        return Scaffold(
          appBar: AppBar(
            title: Text('List · ${record.sheetDate}'),
            actions: [
              TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MonthSummaryPage(recordId: record.id),
                    ),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('Summary / PDF'),
              ),
            ],
          ),
          body: Column(
            children: [
              // Summary header + actions + search
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryMiniCard(
                            label: 'Units sold',
                            value: _fmt(units),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SummaryMiniCard(
                            label: 'Grand total',
                            value: _fmt(grandTotal),
                            accent: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SummaryMiniCard(
                            label: 'Remaining',
                            value:
                                '${rem > 0 ? '▲ ' : rem < 0 ? '▼ ' : '= '}${_fmt(rem.abs())}',
                            error: rem < 0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: allItems.isEmpty
                                ? null
                                : () {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CounterWizardPage(
                                          recordId: record.id,
                                          startIndex: record.currentIndex,
                                        ),
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.touch_app_outlined, size: 18),
                            label: const Text('Go through items'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _finishAndSave(record),
                            icon: const Icon(Icons.save_outlined, size: 18),
                            label: const Text('Save Month'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Search product, code, or section…',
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
                  ],
                ),
              ),
              const Divider(height: 1),

              // Sectioned items list
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final sec in sections) ...[
                      Builder(
                        builder: (context) {
                          final secItems = _store.itemsForSection(sec.id);
                          final secMatches =
                              q.isEmpty || sec.name.toLowerCase().contains(q);
                          final visibleItems = secMatches
                              ? secItems
                              : secItems
                                  .where(
                                    (i) =>
                                        i.name.toLowerCase().contains(q) ||
                                        i.code.toLowerCase().contains(q),
                                  )
                                  .toList();

                          if (visibleItems.isEmpty) {
                            return const SizedBox.shrink();
                          }

                          int secTotal = 0;
                          for (final item in secItems) {
                            final qty = record.quantities[item.id] ?? 0;
                            if (qty > 0 && item.price > 0) {
                              secTotal += qty * item.price;
                            }
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                margin: const EdgeInsets.only(top: 6, bottom: 8),
                                decoration: BoxDecoration(
                                  color: colorScheme.inverseSurface,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  sec.name,
                                  style: textTheme.titleSmall?.copyWith(
                                    color: colorScheme.onInverseSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              for (final item in visibleItems)
                                _ListItemCard(
                                  key: ValueKey(item.id),
                                  item: item,
                                  qty: record.quantities[item.id] ?? 0,
                                  fmt: _fmt,
                                  onChanged: (newQty) =>
                                      _updateQty(record, item, newQty),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                margin: const EdgeInsets.only(bottom: 14),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Section Total',
                                      style: textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      _fmt(secTotal),
                                      style: textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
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

class _SummaryMiniCard extends StatelessWidget {
  const _SummaryMiniCard({
    required this.label,
    required this.value,
    this.accent = false,
    this.error = false,
  });

  final String label;
  final String value;
  final bool accent;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: error
                  ? colorScheme.error
                  : accent
                      ? colorScheme.primary
                      : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ListItemCard extends StatefulWidget {
  const _ListItemCard({
    super.key,
    required this.item,
    required this.qty,
    required this.fmt,
    required this.onChanged,
  });

  final RateItem item;
  final int qty;
  final String Function(int) fmt;
  final ValueChanged<int> onChanged;

  @override
  State<_ListItemCard> createState() => _ListItemCardState();
}

class _ListItemCardState extends State<_ListItemCard> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.qty > 0 ? '${widget.qty}' : '',
    );
  }

  @override
  void didUpdateWidget(covariant _ListItemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.qty != widget.qty) {
      final expected = widget.qty > 0 ? '${widget.qty}' : '';
      if (_ctrl.text != expected) {
        _ctrl.text = expected;
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final active = widget.qty > 0;
    final amount = (active && widget.item.price > 0)
        ? widget.qty * widget.item.price
        : 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: active
            ? colorScheme.primaryContainer.withAlpha(75)
            : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  widget.item.code.isEmpty ? '—' : widget.item.code,
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.item.name,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Price',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      widget.item.price > 0
                          ? widget.fmt(widget.item.price)
                          : 'Not printed',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 96,
                child: TextField(
                  controller: _ctrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Sold',
                    hintText: '0',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onChanged: (v) {
                    final n = int.tryParse(v.trim()) ?? 0;
                    widget.onChanged(n);
                  },
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Amount',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      amount > 0 ? widget.fmt(amount) : '—',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
