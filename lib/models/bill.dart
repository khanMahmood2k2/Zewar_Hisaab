import 'dart:convert';

/// A saved bill record. Stored locally and synced to PocketBase when signed in.
class SavedBill {
  SavedBill({
    required this.id,
    required this.createdAt,
    required this.shopName,
    required this.weightGrams,
    required this.karat,
    required this.total,
    this.remoteId,
  });

  final String id;
  final DateTime createdAt;
  final String shopName;
  final double weightGrams;
  final int karat;
  final double total;

  /// PocketBase record id once backed up, or null if only saved locally.
  final String? remoteId;

  bool get isBackedUp => remoteId != null && remoteId!.isNotEmpty;

  SavedBill copyWith({
    String? id,
    DateTime? createdAt,
    String? shopName,
    double? weightGrams,
    int? karat,
    double? total,
    String? remoteId,
  }) =>
      SavedBill(
        id: id ?? this.id,
        createdAt: createdAt ?? this.createdAt,
        shopName: shopName ?? this.shopName,
        weightGrams: weightGrams ?? this.weightGrams,
        karat: karat ?? this.karat,
        total: total ?? this.total,
        remoteId: remoteId ?? this.remoteId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'shopName': shopName,
        'weightGrams': weightGrams,
        'karat': karat,
        'total': total,
        if (remoteId != null) 'remoteId': remoteId,
      };

  factory SavedBill.fromJson(Map<String, dynamic> j) => SavedBill(
        id: j['id'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        shopName: j['shopName'] as String,
        weightGrams: (j['weightGrams'] as num).toDouble(),
        karat: (j['karat'] as num).toInt(),
        total: (j['total'] as num).toDouble(),
        remoteId: j['remoteId'] as String?,
      );

  static String encodeList(List<SavedBill> l) =>
      jsonEncode(l.map((e) => e.toJson()).toList());

  static List<SavedBill> decodeList(String s) => (jsonDecode(s) as List)
      .map((e) => SavedBill.fromJson(e as Map<String, dynamic>))
      .toList();
}
