class RateItem {
  const RateItem({
    required this.id,
    required this.sectionId,
    required this.code,
    required this.name,
    required this.price,
    required this.sortOrder,
  });

  final String id;
  final String sectionId;
  final String code;
  final String name;
  final int price;
  final int sortOrder;

  RateItem copyWith({
    String? id,
    String? sectionId,
    String? code,
    String? name,
    int? price,
    int? sortOrder,
  }) {
    return RateItem(
      id: id ?? this.id,
      sectionId: sectionId ?? this.sectionId,
      code: code ?? this.code,
      name: name ?? this.name,
      price: price ?? this.price,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sectionId': sectionId,
        'code': code,
        'name': name,
        'price': price,
        'sortOrder': sortOrder,
      };

  factory RateItem.fromJson(Map<String, dynamic> json) {
    return RateItem(
      id: json['id'] as String,
      sectionId: json['sectionId'] as String,
      code: (json['code'] as String?) ?? '',
      name: json['name'] as String,
      price: (json['price'] as num?)?.toInt() ?? 0,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }
}
