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

  // All sections open by default; collapsed section IDs are added when toggled.
  final Set<String> _collapsedSections = {};

  // FocusNodes & GlobalKeys for seamless keyboard "Next" auto-scroll.
  final Map<String, FocusNode> _focusNodes = {};
  final Map<String, GlobalKey> _itemKeys = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  FocusNode _focusNodeFor(String itemId) {
    return _focusNodes.putIfAbsent(itemId, () => FocusNode());
  }

  GlobalKey _keyFor(String itemId) {
    return _itemKeys.putIfAbsent(itemId, () => GlobalKey());
  }

  void _focusAndScrollToNext(List<RateItem> visibleItems, int currentIndex) {
    final nextIndex = currentIndex + 1;
    if (nextIndex >= visibleItems.length) {
      FocusScope.of(context).unfocus();
      return;
    }

    final nextItem = visibleItems[nextIndex];
    final nextNode = _focusNodeFor(nextItem.id);
    nextNode.requestFocus();

    final ctx = _itemKeys[nextItem.id]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        alignment: 0.25,
      );
    }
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
            appBar: AppBar(title: const Text('Stock List')),
            body: const Center(child: Text('Record not found.')),
          );
        }

        final sections = [..._store.sections]
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        final allItems = _store.orderedItems;
        final stock = record.stockAmount(allItems);
        final q = _query.trim().toLowerCase();

        // Collect all currently visible (expanded & matching) items in order for keyboard next navigation
        final sectionVisibleMap = <String, List<RateItem>>{};
        final flatVisibleItems = <RateItem>[];
        for (final sec in sections) {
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
          sectionVisibleMap[sec.id] = visibleItems;
          final isExpanded = q.isNotEmpty || !_collapsedSections.contains(sec.id);
          if (isExpanded) {
            flatVisibleItems.addAll(visibleItems);
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              record.sheetDate,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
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
              // Summary header + One by One + Search
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryMiniCard(
                            label: 'Stock',
                            value: _fmt(stock),
                            accent: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SummaryMiniCard(
                            label: 'Balance',
                            value: _fmt(record.balance),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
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
                        icon: const Icon(Icons.swipe_outlined, size: 18),
                        label: const Text('One by One'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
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

              // Sectioned items list (auto-saves on every change)
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.manual,
                  children: [
                    for (final sec in sections) ...[
                      Builder(
                        builder: (context) {
                          final secItems = _store.itemsForSection(sec.id);
                          final visibleItems = sectionVisibleMap[sec.id] ?? [];

                          if (visibleItems.isEmpty) {
                            return const SizedBox.shrink();
                          }

                          final isExpanded = q.isNotEmpty ||
                              !_collapsedSections.contains(sec.id);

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
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  setState(() {
                                    if (_collapsedSections.contains(sec.id)) {
                                      _collapsedSections.remove(sec.id);
                                    } else {
                                      _collapsedSections.add(sec.id);
                                    }
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  margin: const EdgeInsets.only(
                                      top: 6, bottom: 8),
                                  decoration: BoxDecoration(
                                    color: colorScheme.inverseSurface,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          sec.name,
                                          style: textTheme.titleSmall?.copyWith(
                                            color: colorScheme.onInverseSurface,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _fmt(secTotal),
                                        style: textTheme.labelLarge?.copyWith(
                                          color: colorScheme.onInverseSurface
                                              .withAlpha(220),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        isExpanded
                                            ? Icons.expand_less
                                            : Icons.expand_more,
                                        color: colorScheme.onInverseSurface,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (isExpanded) ...[
                                for (final item in visibleItems)
                                  Builder(
                                    builder: (context) {
                                      final flatIdx = flatVisibleItems
                                          .indexWhere((x) => x.id == item.id);
                                      final isLast = flatIdx ==
                                          flatVisibleItems.length - 1;
                                      return _ListItemCard(
                                        key: _keyFor(item.id),
                                        item: item,
                                        qty: record.quantities[item.id] ?? 0,
                                        fmt: _fmt,
                                        focusNode: _focusNodeFor(item.id),
                                        isLast: isLast,
                                        onNext: () => _focusAndScrollToNext(
                                          flatVisibleItems,
                                          flatIdx,
                                        ),
                                        onChanged: (newQty) =>
                                            _updateQty(record, item, newQty),
                                      );
                                    },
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
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent
            ? colorScheme.primaryContainer.withAlpha(110)
            : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accent
              ? colorScheme.primary.withAlpha(100)
              : colorScheme.outlineVariant,
        ),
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
              color: accent ? colorScheme.primary : null,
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
    required this.focusNode,
    required this.isLast,
    required this.onNext,
    required this.onChanged,
  });

  final RateItem item;
  final int qty;
  final String Function(int) fmt;
  final FocusNode focusNode;
  final bool isLast;
  final VoidCallback onNext;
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
                width: 104,
                child: TextField(
                  controller: _ctrl,
                  focusNode: widget.focusNode,
                  keyboardType: TextInputType.number,
                  textInputAction: widget.isLast
                      ? TextInputAction.done
                      : TextInputAction.next,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Available',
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
                  onSubmitted: (_) => widget.onNext(),
                  onEditingComplete: widget.onNext,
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
