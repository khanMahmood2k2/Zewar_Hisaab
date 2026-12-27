import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/gold_shop.dart';

class SavedShops {
  static const _key = 'map.savedShops.v1';
  final _shops = <String, GoldShop>{};

  int get length => _shops.length;
  bool contains(GoldShop shop) => _shops.containsKey(shop.id);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    for (final row in prefs.getStringList(_key) ?? const <String>[]) {
      try {
        final data = jsonDecode(row) as Map<String, dynamic>;
        final shop = GoldShop.fromJson(data).copyWith(
          isLiveDiscovered: data['live'] == true,
        );
        _shops[shop.id] = shop;
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
    }
  }

  // Keep live discoveries available offline, preferring current shop data.
  Iterable<GoldShop> resolve(Iterable<GoldShop> current) {
    final result = Map.of(_shops);
    for (final shop in current.where(contains)) {
      result[shop.id] = shop;
    }
    return result.values;
  }

  Future<void> toggle(GoldShop shop) async {
    final next = Map.of(_shops);
    if (next.remove(shop.id) == null) next[shop.id] = shop;
    final prefs = await SharedPreferences.getInstance();
    final rows = next.values
        .map((s) => jsonEncode({
              ...s.toJson(),
              'live': s.isLiveDiscovered,
            }))
        .toList();
    if (!await prefs.setStringList(_key, rows)) {
      throw StateError('Could not save bookmarks');
    }
    _shops
      ..clear()
      ..addAll(next);
  }
}

class ShopSearch {
  ShopSearch(String query, {this.center, this.radiusKm = 0})
      : terms = query.toLowerCase().trim().split(RegExp(r'\s+'));
  final List<String> terms;
  final LatLng? center;
  final int radiusKm;

  bool matches(GoldShop shop) {
    final origin = center;
    if (origin != null &&
        radiusKm > 0 &&
        shop.distanceMetersFrom(origin.latitude, origin.longitude) >
            radiusKm * 1000) {
      return false;
    }
    if (terms.first.isEmpty) return true;
    final text = '${shop.name} ${shop.city} ${shop.address}'.toLowerCase();
    return terms.every(text.contains);
  }
}
