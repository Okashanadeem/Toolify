import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/rate_list_storage.dart';
import '../models/monthly_record.dart';
import '../models/rate_item.dart';
import 'rate_list_view_page.dart';

class CounterWizardPage extends StatefulWidget {
  const CounterWizardPage({
    super.key,
    required this.recordId,
    this.startIndex = 0,
  });

  final String recordId;
  final int startIndex;

  @override
  State<CounterWizardPage> createState() => _CounterWizardPageState();
}

class _CounterWizardPageState extends State<CounterWizardPage> {
  final RateListStore _store = RateListStore.instance;
  late int _index;
  final TextEditingController _qtyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _index = widget.startIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncController());
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  String _fmt(int n) => NumberFormat('#,##0', 'en_US').format(n);

  void _syncController() {
    final items = _store.orderedItems;
    final record = _store.recordById(widget.recordId);
    if (items.isEmpty || record == null) return;
    final clamped = _index.clamp(0, items.length - 1);
    if (clamped != _index) {
      setState(() => _index = clamped);
    }
    final q = record.quantities[items[_index].id] ?? 0;
    _qtyCtrl.text = q > 0 ? '$q' : '';
    _qtyCtrl.selection = TextSelection.fromPosition(
      TextPosition(offset: _qtyCtrl.text.length),
    );
  }

  Future<void> _setQuantity(
    MonthlyRecord record,
    RateItem item,
    int qty,
  ) async {
    final clamped = qty.clamp(0, 99999);
    final updatedQty = Map<String, int>.from(record.quantities);
    if (clamped > 0) {
      updatedQty[item.id] = clamped;
    } else {
      updatedQty.remove(item.id);
    }
    await _store.updateMonthlyRecord(
      record.copyWith(quantities: updatedQty, currentIndex: _index),
    );
  }

  Future<void> _goTo(MonthlyRecord record, int newIndex, int totalCount) async {
    final clamped = newIndex.clamp(0, totalCount - 1);
    setState(() => _index = clamped);
    await _store.updateMonthlyRecord(record.copyWith(currentIndex: clamped));
    _syncController();
  }

  void _openListView() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => RateListViewPage(recordId: widget.recordId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final record = _store.recordById(widget.recordId);
        final items = _store.orderedItems;

        if (record == null || items.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Counter')),
            body: const Center(child: Text('No items available.')),
          );
        }

        final safeIndex = _index.clamp(0, items.length - 1);
        final item = items[safeIndex];
        final section = _store.sectionById(item.sectionId);
        final qty = record.quantities[item.id] ?? 0;
        final lineAmount = (qty > 0 && item.price > 0) ? qty * item.price : 0;

        // Build section jump entries (first item index per section)
        final sectionJumpEntries = <({int index, String name})>[];
        String? lastSecId;
        for (var i = 0; i < items.length; i++) {
          if (items[i].sectionId != lastSecId) {
            lastSecId = items[i].sectionId;
            sectionJumpEntries.add((
              index: i,
              name: _store.sectionById(lastSecId)?.name ?? 'Section',
            ));
          }
        }

        int currentSectionStart = sectionJumpEntries.first.index;
        for (final entry in sectionJumpEntries) {
          if (entry.index <= safeIndex) {
            currentSectionStart = entry.index;
          }
        }

        final totalUnits = record.totalUnits(items);
        final grandTotal = record.grandTotal(items);

        return Scaffold(
          appBar: AppBar(
            leading: TextButton(
              onPressed: _openListView,
              child: const Text('Done ✓'),
            ),
            leadingWidth: 78,
            title: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                value: currentSectionStart,
                items: [
                  for (final entry in sectionJumpEntries)
                    DropdownMenuItem<int>(
                      value: entry.index,
                      child: Text(
                        entry.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (val) {
                  if (val != null) _goTo(record, val, items.length);
                },
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Center(
                  child: Text(
                    '${safeIndex + 1} / ${items.length}',
                    style: textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: (safeIndex + 1) / items.length,
                  minHeight: 5,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 22,
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${section?.name ?? ''}${item.code.isNotEmpty ? '  ·  ${item.code}' : ''}',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              item.name,
                              textAlign: TextAlign.center,
                              style: textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              item.price > 0
                                  ? 'Price: ${_fmt(item.price)}'
                                  : 'Price: Not printed',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Stepper
                            Row(
                              children: [
                                SizedBox(
                                  width: 60,
                                  height: 60,
                                  child: OutlinedButton(
                                    onPressed: () {
                                      final next = (qty - 1).clamp(0, 99999);
                                      _qtyCtrl.text = next > 0 ? '$next' : '';
                                      _setQuantity(record, item, next);
                                    },
                                    style: OutlinedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: const Text(
                                      '−',
                                      style: TextStyle(fontSize: 28),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _qtyCtrl,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: textTheme.displaySmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: '0',
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              vertical: 10),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(
                                          color: colorScheme.primary,
                                          width: 2,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(
                                          color: colorScheme.primary,
                                          width: 2.5,
                                        ),
                                      ),
                                    ),
                                    onChanged: (v) {
                                      final n = int.tryParse(v.trim()) ?? 0;
                                      _setQuantity(record, item, n);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 60,
                                  height: 60,
                                  child: OutlinedButton(
                                    onPressed: () {
                                      final next = (qty + 1).clamp(0, 99999);
                                      _qtyCtrl.text = '$next';
                                      _setQuantity(record, item, next);
                                    },
                                    style: OutlinedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: const Text(
                                      '+',
                                      style: TextStyle(fontSize: 28),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Quick-tap chips 1..5
                            Row(
                              children: [
                                for (var n = 1; n <= 5; n++) ...[
                                  if (n > 1) const SizedBox(width: 6),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () {
                                        _qtyCtrl.text = '$n';
                                        _setQuantity(record, item, n);
                                      },
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      child: Text(
                                        '$n',
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Amount',
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              item.price > 0 ? _fmt(lineAmount) : '—',
                              style: textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Bottom Navigation & Live Totals
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 1,
                            child: OutlinedButton(
                              onPressed: safeIndex == 0
                                  ? null
                                  : () => _goTo(
                                      record, safeIndex - 1, items.length),
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                              ),
                              child: const Text('← Back'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton(
                              onPressed: () {
                                if (safeIndex == items.length - 1) {
                                  _openListView();
                                } else {
                                  _goTo(record, safeIndex + 1, items.length);
                                }
                              },
                              style: FilledButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                              ),
                              child: Text(
                                safeIndex == items.length - 1
                                    ? 'Finish ✓'
                                    : 'Next →',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Units: ${_fmt(totalUnits)}',
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Total: ${_fmt(grandTotal)}',
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
