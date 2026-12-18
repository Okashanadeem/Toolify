import 'rate_item.dart';
import 'rate_section.dart';

class MonthlyRecord {
  const MonthlyRecord({
    required this.id,
    required this.sheetDate,
    required this.balance,
    required this.cashMoney,
    required this.quantities,
    required this.currentIndex,
    required this.isFinalized,
    required this.updatedAt,
    this.snapshotSections,
    this.snapshotItems,
  });

  final String id;
  final String sheetDate; // YYYY-MM-DD
  final int balance; // Vendor balance to pay (required)
  final int cashMoney; // Available cash money (optional)
  final Map<String, int> quantities; // Available stock quantities
  final int currentIndex;
  final bool isFinalized;
  final String updatedAt;
  final List<RateSection>? snapshotSections;
  final List<RateItem>? snapshotItems;

  int totalUnits(List<RateItem> catalogItems) {
    int total = 0;
    for (final item in catalogItems) {
      total += quantities[item.id] ?? 0;
    }
    return total;
  }

  /// Sum of (available qty * price) across all items.
  int stockAmount(List<RateItem> catalogItems) {
    int total = 0;
    for (final item in catalogItems) {
      final qty = quantities[item.id] ?? 0;
      if (qty > 0 && item.price > 0) {
        total += qty * item.price;
      }
    }
    return total;
  }

  /// Total = Stock + Cash Money.
  int totalAmount(List<RateItem> catalogItems) {
    return stockAmount(catalogItems) + cashMoney;
  }

  /// Remaining = Balance - Total.
  /// Positive (> 0): amount to pay vendor.
  /// Negative (< 0): profit amount.
  /// Zero (== 0): settled.
  int remainingBalance(List<RateItem> catalogItems) {
    return balance - totalAmount(catalogItems);
  }

  MonthlyRecord copyWith({
    String? id,
    String? sheetDate,
    int? balance,
    int? cashMoney,
    Map<String, int>? quantities,
    int? currentIndex,
    bool? isFinalized,
    String? updatedAt,
    List<RateSection>? snapshotSections,
    List<RateItem>? snapshotItems,
    bool clearSnapshot = false,
  }) {
    return MonthlyRecord(
      id: id ?? this.id,
      sheetDate: sheetDate ?? this.sheetDate,
      balance: balance ?? this.balance,
      cashMoney: cashMoney ?? this.cashMoney,
      quantities: quantities ?? this.quantities,
      currentIndex: currentIndex ?? this.currentIndex,
      isFinalized: isFinalized ?? this.isFinalized,
      updatedAt: updatedAt ?? this.updatedAt,
      snapshotSections:
          clearSnapshot ? null : (snapshotSections ?? this.snapshotSections),
      snapshotItems:
          clearSnapshot ? null : (snapshotItems ?? this.snapshotItems),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sheetDate': sheetDate,
        'balance': balance,
        'cashMoney': cashMoney,
        'quantities': quantities,
        'currentIndex': currentIndex,
        'isFinalized': isFinalized,
        'updatedAt': updatedAt,
        if (snapshotSections != null)
          'snapshotSections':
              snapshotSections!.map((s) => s.toJson()).toList(),
        if (snapshotItems != null)
          'snapshotItems': snapshotItems!.map((i) => i.toJson()).toList(),
      };

  factory MonthlyRecord.fromJson(Map<String, dynamic> json) {
    final rawQty = json['quantities'] as Map<String, dynamic>? ?? const {};
    final parsedQty = <String, int>{};
    for (final entry in rawQty.entries) {
      final v = (entry.value as num?)?.toInt() ?? 0;
      if (v > 0) {
        parsedQty[entry.key] = v;
      }
    }

    final rawSnapSections = json['snapshotSections'] as List<dynamic>?;
    final rawSnapItems = json['snapshotItems'] as List<dynamic>?;

    return MonthlyRecord(
      id: json['id'] as String,
      sheetDate: (json['sheetDate'] as String?) ?? '',
      balance: ((json['balance'] ?? json['budget']) as num?)?.toInt() ?? 0,
      cashMoney:
          ((json['cashMoney'] ?? json['cashAvailable']) as num?)?.toInt() ?? 0,
      quantities: parsedQty,
      currentIndex: (json['currentIndex'] as num?)?.toInt() ?? 0,
      isFinalized: (json['isFinalized'] as bool?) ?? false,
      updatedAt: (json['updatedAt'] as String?) ?? '',
      snapshotSections: rawSnapSections
          ?.map((e) => RateSection.fromJson(e as Map<String, dynamic>))
          .toList(),
      snapshotItems: rawSnapItems
          ?.map((e) => RateItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
