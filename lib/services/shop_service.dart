import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/gold_shop.dart';
import 'pocketbase_service.dart';

/// Fetches and manages gold shops and user reviews backed by PocketBase
/// (`gold_shops` and `shop_reviews`), with offline cache and starter Pakistan
/// Sarafa Bazaar locations so the map is always populated.
class ShopService {
  ShopService._();
  static final instance = ShopService._();

  static const _shopsCacheKey = 'cached_gold_shops';

  /// Default Pakistani cities with approximate center coordinates.
  static const Map<String, ({double lat, double lng, double zoom})> cityCenters = {
    'All': (lat: 30.3753, lng: 69.3451, zoom: 5.5),
    'Lahore': (lat: 31.5497, lng: 74.3436, zoom: 12.2),
    'Karachi': (lat: 24.8607, lng: 67.0300, zoom: 12.2),
    'Islamabad': (lat: 33.7077, lng: 73.0400, zoom: 12.5),
    'Rawalpindi': (lat: 33.6138, lng: 73.0585, zoom: 13.0),
    'Faisalabad': (lat: 31.4187, lng: 73.0791, zoom: 13.0),
    'Multan': (lat: 30.1978, lng: 71.4697, zoom: 13.0),
    'Peshawar': (lat: 34.0080, lng: 71.5681, zoom: 13.0),
    'Quetta': (lat: 30.1841, lng: 67.0014, zoom: 13.0),
    'Hyderabad': (lat: 25.3960, lng: 68.3578, zoom: 12.8),
    'Gujranwala': (lat: 32.1617, lng: 74.1883, zoom: 12.8),
    'Sialkot': (lat: 32.4945, lng: 74.5229, zoom: 12.8),
  };

  /// Built-in fallback shops used only when PocketBase is unreachable and no
  /// cache exists yet.
  static const List<GoldShop> _fallbackShops = [
    GoldShop(
      id: 'seed_lhr_rangmahal',
      name: 'Rang Mahal Sarafa Bazaar',
      city: 'Lahore',
      address: 'Shah Alam / Rang Mahal, Walled City, Lahore',
      latitude: 31.5761,
      longitude: 74.3168,
    ),
    GoldShop(
      id: 'seed_lhr_liberty',
      name: 'Liberty Market Jewellers',
      city: 'Lahore',
      address: 'Liberty Roundabout, Gulberg III, Lahore',
      latitude: 31.5112,
      longitude: 74.3414,
    ),
    GoldShop(
      id: 'seed_khi_saddar',
      name: 'Saddar Sarafa Bazaar',
      city: 'Karachi',
      address: 'Sarafa Bazaar, Saddar / Mithadar, Karachi',
      latitude: 24.8532,
      longitude: 67.0011,
    ),
    GoldShop(
      id: 'seed_khi_tariq',
      name: 'Tariq Road Gold Market',
      city: 'Karachi',
      address: 'PECHS Block 2, Tariq Road, Karachi',
      latitude: 24.8719,
      longitude: 67.0595,
    ),
    GoldShop(
      id: 'seed_isb_f7',
      name: 'Jinnah Super Jewellers (F-7)',
      city: 'Islamabad',
      address: 'Bhittai Road, F-7 Markaz, Islamabad',
      latitude: 33.7215,
      longitude: 73.0561,
    ),
    GoldShop(
      id: 'seed_isb_f10',
      name: 'F-10 Markaz Gold Market',
      city: 'Islamabad',
      address: 'F-10 Markaz, Islamabad',
      latitude: 33.6946,
      longitude: 73.0126,
    ),
    GoldShop(
      id: 'seed_rwp_raja',
      name: 'Sarafa Bazaar (Raja Bazaar)',
      city: 'Rawalpindi',
      address: 'Bara Market / Sarafa Bazaar, Rawalpindi',
      latitude: 33.6138,
      longitude: 73.0585,
    ),
    GoldShop(
      id: 'seed_fsd_sarafa',
      name: 'Sarafa Bazaar Faisalabad',
      city: 'Faisalabad',
      address: 'Clock Tower / Katchery Bazaar, Faisalabad',
      latitude: 31.4187,
      longitude: 73.0791,
    ),
    GoldShop(
      id: 'seed_mux_agahi',
      name: 'Hussain Agahi Sarafa Bazaar',
      city: 'Multan',
      address: 'Hussain Agahi Road, Multan',
      latitude: 30.1978,
      longitude: 71.4697,
    ),
    GoldShop(
      id: 'seed_pew_qissa',
      name: 'Qissa Khwani Sarafa Bazaar',
      city: 'Peshawar',
      address: 'Andar Shehr / Qissa Khwani, Peshawar',
      latitude: 34.0080,
      longitude: 71.5681,
    ),
    GoldShop(
      id: 'seed_uet_liaquat',
      name: 'Liaquat Bazaar Jewellers',
      city: 'Quetta',
      address: 'Liaquat Bazaar, Quetta',
      latitude: 30.1841,
      longitude: 67.0014,
    ),
  ];

  /// Fetches shops along with their aggregated star ratings and review counts.
  Future<({List<GoldShop> shops, bool fromServer})> fetchShops() async {
    final prefs = await SharedPreferences.getInstance();
    final pb = PocketBaseService.instance.pb;

    try {
      final shopRecords = await pb
          .collection('gold_shops')
          .getFullList(sort: 'name')
          .timeout(const Duration(seconds: 7));

      final Map<String, List<int>> ratingsByShop = {};
      try {
        final reviewRecords = await pb
            .collection('shop_reviews')
            .getFullList(fields: 'shop,rating')
            .timeout(const Duration(seconds: 6));
        for (final r in reviewRecords) {
          final shopId = r.getStringValue('shop');
          final rating = r.getIntValue('rating');
          if (shopId.isNotEmpty && rating >= 1 && rating <= 5) {
            ratingsByShop.putIfAbsent(shopId, () => []).add(rating);
          }
        }
      } catch (_) {
        // Reviews unreadable or empty; still return shops.
      }

      final shops = shopRecords.map((r) {
        final ratings = ratingsByShop[r.id] ?? const [];
        final avg = ratings.isEmpty
            ? 0.0
            : ratings.reduce((a, b) => a + b) / ratings.length;
        return GoldShop(
          id: r.id,
          name: r.getStringValue('name'),
          city: r.getStringValue('city'),
          address: r.getStringValue('address'),
          latitude: r.getDoubleValue('latitude'),
          longitude: r.getDoubleValue('longitude'),
          phone: r.getStringValue('phone'),
          addedBy: r.getStringValue('added_by'),
          averageRating: avg,
          reviewCount: ratings.length,
        );
      }).toList();

      await prefs.setString(
        _shopsCacheKey,
        jsonEncode(shops.map((s) => s.toJson()).toList()),
      );
      return (shops: shops, fromServer: true);
    } catch (_) {
      final cachedRaw = prefs.getString(_shopsCacheKey);
      if (cachedRaw != null) {
        try {
          final decoded = (jsonDecode(cachedRaw) as List)
              .map((e) => GoldShop.fromJson(e as Map<String, dynamic>))
              .toList();
          if (decoded.isNotEmpty) {
            return (shops: decoded, fromServer: false);
          }
        } catch (_) {}
      }
      return (shops: List<GoldShop>.from(_fallbackShops), fromServer: false);
    }
  }

  /// Fetches all user reviews for a specific shop, newest first.
  Future<List<ShopReview>> fetchReviews(String shopId) async {
    final pb = PocketBaseService.instance.pb;
    final escaped = shopId.replaceAll('"', '\\"');
    final records = await pb
        .collection('shop_reviews')
        .getFullList(
          filter: 'shop = "$escaped"',
          sort: '-created',
        )
        .timeout(const Duration(seconds: 7));

    return records
        .map((r) => ShopReview(
              id: r.id,
              shopId: r.getStringValue('shop'),
              reviewerId: r.getStringValue('reviewer'),
              reviewerName: r.getStringValue('reviewer_name').isNotEmpty
                  ? r.getStringValue('reviewer_name')
                  : 'App user',
              rating: r.getIntValue('rating'),
              comment: r.getStringValue('comment'),
              createdAt: DateTime.tryParse(r.created) ?? DateTime.now(),
            ))
        .toList();
  }

  /// Adds a new gold shop pin to PocketBase `gold_shops`.
  Future<GoldShop> addShop({
    required String name,
    required String city,
    required String address,
    required double latitude,
    required double longitude,
    String phone = '',
  }) async {
    final pbSvc = PocketBaseService.instance;
    if (!pbSvc.signedIn || pbSvc.userId == null) {
      throw StateError('Sign in to add a shop.');
    }

    final record = await pbSvc.pb.collection('gold_shops').create(body: {
      'name': name.trim(),
      'city': city.trim(),
      'address': address.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'phone': phone.trim(),
      'added_by': pbSvc.userId,
    });

    return GoldShop(
      id: record.id,
      name: record.getStringValue('name'),
      city: record.getStringValue('city'),
      address: record.getStringValue('address'),
      latitude: record.getDoubleValue('latitude'),
      longitude: record.getDoubleValue('longitude'),
      phone: record.getStringValue('phone'),
      addedBy: record.getStringValue('added_by'),
    );
  }

  /// Submits a star rating & written review to PocketBase `shop_reviews`.
  Future<ShopReview> submitReview({
    required String shopId,
    required int rating,
    required String comment,
  }) async {
    final pbSvc = PocketBaseService.instance;
    if (!pbSvc.signedIn || pbSvc.userId == null) {
      throw StateError('Sign in to review a shop.');
    }

    final displayName = (pbSvc.userName != null && pbSvc.userName!.isNotEmpty)
        ? pbSvc.userName!
        : ((pbSvc.userEmail != null && pbSvc.userEmail!.contains('@'))
            ? pbSvc.userEmail!.split('@').first
            : 'App user');

    final record = await pbSvc.pb.collection('shop_reviews').create(body: {
      'shop': shopId,
      'reviewer': pbSvc.userId,
      'reviewer_name': displayName,
      'rating': rating,
      'comment': comment.trim(),
    });

    return ShopReview(
      id: record.id,
      shopId: shopId,
      reviewerId: pbSvc.userId!,
      reviewerName: displayName,
      rating: rating,
      comment: comment.trim(),
      createdAt: DateTime.tryParse(record.created) ?? DateTime.now(),
    );
  }

  Future<void> deleteReview(String reviewId) =>
      PocketBaseService.instance.pb.collection('shop_reviews').delete(reviewId);
}
