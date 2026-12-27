import 'dart:convert';
import 'dart:math';
import '../core/bill_calculator.dart';
import '../core/units.dart';

/// Older records contain a summary only. Never substitute a current gold rate.
class SavedBill {
  const SavedBill({
    required this.id,
    required this.createdAt,
    required this.shopName,
    required this.weightGrams,
    required this.karat,
    required this.total,
    this.remoteId,
    this.calculation,
    this.pending = false,
  });

  final String id;
  final DateTime createdAt;
  final String shopName;
  final double weightGrams;
  final int karat;
  final double total;
  final String? remoteId;
  final BillInput? calculation;
  final bool pending;

  bool get isBackedUp => remoteId != null && !pending;

  static String newId() {
    const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return List.generate(15, (_) => alphabet[random.nextInt(alphabet.length)])
        .join();
  }

  SavedBill copyWith(
          {String? id, String? remoteId, bool? pending, DateTime? createdAt}) =>
      SavedBill(
        id: id ?? this.id,
        createdAt: createdAt ?? this.createdAt,
        shopName: shopName,
        weightGrams: weightGrams,
        karat: karat,
        total: total,
        remoteId: remoteId ?? this.remoteId,
        calculation: calculation,
        pending: pending ?? this.pending,
      );

  Map<String, dynamic>? get details {
    final c = calculation;
    if (c == null) return null;
    return {
      'rate24k': c.ratePerTola24k,
      'makingPercent': c.makingPercent,
      if (c.makingAmount != null) 'makingAmount': c.makingAmount,
      'wastagePercent': c.wastagePercent,
      'stonesCost': c.stonesCost,
      if (c.shopTotal != null) 'shopTotal': c.shopTotal,
    };
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'shopName': shopName,
        'weightGrams': weightGrams,
        'karat': karat,
        'total': total,
        if (remoteId != null) 'remoteId': remoteId,
        if (pending) 'pending': true,
        if (calculation != null) 'calculation': details,
      };

  factory SavedBill.fromJson(Map<String, dynamic> j) {
    final grams = (j['weightGrams'] as num).toDouble();
    final purity = (j['karat'] as num).toInt();
    final data = j['calculation'];
    BillInput? input;
    if (data is Map && data['rate24k'] is num) {
      try {
        final candidate = BillInput(
          weightGrams: grams,
          karat: Karat.values.firstWhere((k) => k.value == purity),
          ratePerTola24k: (data['rate24k'] as num).toDouble(),
          makingPercent: (data['makingPercent'] as num).toDouble(),
          makingAmount: (data['makingAmount'] as num?)?.toDouble(),
          wastagePercent: (data['wastagePercent'] as num).toDouble(),
          stonesCost: (data['stonesCost'] as num).toDouble(),
          shopTotal: (data['shopTotal'] as num?)?.toDouble(),
        );
        final check = BillCalculator.check(candidate);
        if (BillCalculator.difference(
                check.total, (j['total'] as num).toDouble()) ==
            0) {
          input = candidate;
        }
      } catch (_) {
        // Retain the summary if another client wrote incompatible details.
      }
    }
    return SavedBill(
      id: j['id'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
      shopName: j['shopName'] as String,
      weightGrams: grams,
      karat: purity,
      total: (j['total'] as num).toDouble(),
      remoteId: j['remoteId'] as String?,
      pending: j['pending'] == true,
      calculation: input,
    );
  }

  static String encodeList(List<SavedBill> l) =>
      jsonEncode(l.map((e) => e.toJson()).toList());
  static List<SavedBill> decodeList(String s) => (jsonDecode(s) as List)
      .map((e) => SavedBill.fromJson(e as Map<String, dynamic>))
      .toList();
}
