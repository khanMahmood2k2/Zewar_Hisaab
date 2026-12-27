import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/gold_shop.dart';

/// The same snapshot as the PocketBase import. Live records always win.
class ShopCatalog {
  ShopCatalog._(this.shops, this.credits);

  final List<GoldShop> shops;
  final String credits;

  static ShopCatalog? _snapshot;

  static Future<ShopCatalog> load() async {
    final cached = _snapshot;
    if (cached != null) return cached;
    final json = jsonDecode(await rootBundle.loadString(
      'pb_hooks/data/pk_shops_202612.json',
    )) as Map<String, dynamic>;
    return _snapshot = ShopCatalog._(
      (json['shops'] as List)
          .cast<Map<String, dynamic>>()
          .map(GoldShop.fromJson)
          .toList(),
      "${json['sources']}\n\n${json['license']}",
    );
  }
}
