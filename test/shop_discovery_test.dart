import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zewar_hisaab/features/shops/shop_discovery.dart';
import 'package:zewar_hisaab/models/gold_shop.dart';

void main() {
  const shop = GoldShop(
    id: 'osm_node_1',
    name: 'Noor Jewellers',
    city: 'Lahore',
    address: 'Liberty Market',
    latitude: 31.51,
    longitude: 74.3,
    isLiveDiscovered: true,
  );

  test('search combines terms in any order across fields', () {
    expect(ShopSearch(' LIBERTY  noor Lahore ').matches(shop), isTrue);
    expect(ShopSearch('Noor Karachi').matches(shop), isFalse);
  });

  test('distance uses the chosen center and kilometers', () {
    const center = LatLng(31.5, 74.3);
    expect(ShopSearch('', center: center, radiusKm: 1).matches(shop), isFalse);
    expect(ShopSearch('', center: center, radiusKm: 2).matches(shop), isTrue);
    expect(ShopSearch('', center: center).matches(shop), isTrue);
  });

  test('bookmarks persist, prefer current data and can be removed', () async {
    SharedPreferences.setMockInitialValues({});
    final saved = SavedShops();
    await saved.load();
    await saved.toggle(shop);
    final restored = SavedShops();
    await restored.load();
    expect(restored.resolve([]).single.isLiveDiscovered, isTrue);
    final fresh = shop.copyWith(reviewCount: 3);
    expect(restored.resolve([fresh]).single, same(fresh));
    await restored.toggle(fresh);
    final reopened = SavedShops();
    await reopened.load();
    expect(reopened.length, 0);
  });
}
