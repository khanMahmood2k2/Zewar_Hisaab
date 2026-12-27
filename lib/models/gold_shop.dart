import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

/// Represents a gold jewellery shop or Sarafa Bazaar shown on the map.
class GoldShop {
  const GoldShop({
    required this.id,
    required this.name,
    required this.city,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.phone = '',
    this.addedBy = '',
    this.averageRating = 0,
    this.reviewCount = 0,
    this.isLiveDiscovered = false,
  });

  final String id;
  final String name;
  final String city;
  final String address;
  final double latitude;
  final double longitude;
  final String phone;
  final String addedBy;
  final double averageRating;
  final int reviewCount;

  /// True when discovered live from OpenStreetMap Overpass in the current session.
  final bool isLiveDiscovered;

  bool get hasRatings => reviewCount > 0;
  bool get hasPhone => phone.trim().isNotEmpty;
  LatLng get point => LatLng(latitude, longitude);

  /// First clean dialable phone number when a shop lists multiple numbers.
  String get primaryPhone {
    if (!hasPhone) return '';
    final first = phone.split(RegExp(r'[,;/|]')).first.trim();
    return first.replaceAll(RegExp(r'[^0-9+]'), '');
  }

  /// Great-circle (Haversine) distance in meters from `(lat, lng)`.
  double distanceMetersFrom(double lat, double lng) =>
      haversineMeters(lat, lng, latitude, longitude);

  static double haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusM = 6371000.0;
    final p1 = lat1 * math.pi / 180.0;
    final p2 = lat2 * math.pi / 180.0;
    final dp = (lat2 - lat1) * math.pi / 180.0;
    final dl = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dp / 2) * math.sin(dp / 2) +
        math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }

  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000.0;
    return km < 10 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km';
  }

  GoldShop copyWith({
    double? averageRating,
    int? reviewCount,
    bool? isLiveDiscovered,
  }) =>
      GoldShop(
        id: id,
        name: name,
        city: city,
        address: address,
        latitude: latitude,
        longitude: longitude,
        phone: phone,
        addedBy: addedBy,
        averageRating: averageRating ?? this.averageRating,
        reviewCount: reviewCount ?? this.reviewCount,
        isLiveDiscovered: isLiveDiscovered ?? this.isLiveDiscovered,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'city': city,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'phone': phone,
        'added_by': addedBy,
        'average_rating': averageRating,
        'review_count': reviewCount,
      };

  factory GoldShop.fromJson(Map<String, dynamic> j) => GoldShop(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? '',
        city: (j['city'] as String?) ?? '',
        address: (j['address'] as String?) ?? '',
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        phone: (j['phone'] as String?) ?? '',
        addedBy: (j['added_by'] as String?) ?? '',
        averageRating: (j['average_rating'] as num?)?.toDouble() ?? 0,
        reviewCount: (j['review_count'] as num?)?.toInt() ?? 0,
      );
}

/// A user-submitted star rating and written review for a [GoldShop].
class ShopReview {
  const ShopReview({
    required this.id,
    required this.shopId,
    required this.reviewerId,
    required this.reviewerName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String shopId;
  final String reviewerId;
  final String reviewerName;
  final int rating;
  final String comment;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop': shopId,
        'reviewer': reviewerId,
        'reviewer_name': reviewerName,
        'rating': rating,
        'comment': comment,
        'created': createdAt.toIso8601String(),
      };

  factory ShopReview.fromJson(Map<String, dynamic> j) => ShopReview(
        id: j['id'] as String,
        shopId: (j['shop'] as String?) ?? '',
        reviewerId: (j['reviewer'] as String?) ?? '',
        reviewerName: ((j['reviewer_name'] as String?)?.isNotEmpty ?? false)
            ? j['reviewer_name'] as String
            : 'App user',
        rating: (j['rating'] as num?)?.toInt() ?? 0,
        comment: (j['comment'] as String?) ?? '',
        createdAt: j['created'] is String
            ? (DateTime.tryParse(j['created'] as String) ?? DateTime.now())
            : DateTime.now(),
      );
}

/// One turn-by-turn maneuver ("Turn left onto Mall Road") in a route.
class RouteStep {
  const RouteStep({
    required this.type,
    required this.modifier,
    required this.roadName,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.location,
    this.exit,
  });

  /// OSRM maneuver type: depart, turn, continue, new name, merge, on ramp,
  /// off ramp, fork, end of road, roundabout, rotary, arrive, ...
  final String type;

  /// OSRM modifier: left, right, slight left, sharp right, straight, uturn.
  final String modifier;
  final String roadName;

  /// Distance/time travelled AFTER this maneuver until the next one.
  final double distanceMeters;
  final double durationSeconds;

  /// Where the maneuver happens.
  final LatLng location;

  /// Roundabout exit number, when applicable.
  final int? exit;

  bool get isArrive => type == 'arrive';
  bool get isDepart => type == 'depart';

  String _road(bool urdu) => roadName.isEmpty
      ? ''
      : (urdu ? ' $roadName پر' : ' onto $roadName');

  String _dir(bool urdu) {
    if (!urdu) return modifier;
    return switch (modifier) {
      'left' => 'بائیں',
      'right' => 'دائیں',
      'slight left' => 'ہلکا بائیں',
      'slight right' => 'ہلکا دائیں',
      'sharp left' => 'تیز بائیں',
      'sharp right' => 'تیز دائیں',
      'uturn' => 'یو ٹرن',
      _ => 'سیدھا',
    };
  }

  /// Human-readable Google-Maps-style instruction.
  String instruction({bool urdu = false}) {
    final road = _road(urdu);
    final dir = _dir(urdu);
    if (urdu) {
      return switch (type) {
        'depart' => roadName.isEmpty
            ? 'روانہ ہوں'
            : '$roadName پر روانہ ہوں',
        'arrive' => 'آپ اپنی منزل پر پہنچ گئے',
        'roundabout' || 'rotary' => exit != null
            ? 'گول چکر سے $exit نمبر ایگزٹ لیں$road'
            : 'گول چکر میں داخل ہوں$road',
        'continue' || 'new name' => modifier == 'straight' || modifier.isEmpty
            ? 'سیدھا چلتے رہیں$road'
            : '$dir رہیں$road',
        'merge' => 'ضم ہوں$road',
        'on ramp' => 'ریمپ لیں$road',
        'off ramp' => 'ایگزٹ لیں$road',
        'fork' => 'دوراہے پر $dir رہیں$road',
        'end of road' => 'سڑک کے آخر میں $dir مڑیں$road',
        _ => modifier == 'uturn' ? 'یو ٹرن لیں$road' : '$dir مڑیں$road',
      };
    }
    return switch (type) {
      'depart' => roadName.isEmpty ? 'Head out' : 'Head out on $roadName',
      'arrive' => 'You have arrived at your destination',
      'roundabout' || 'rotary' => exit != null
          ? 'At the roundabout, take exit $exit$road'
          : 'Enter the roundabout$road',
      'continue' || 'new name' => modifier == 'straight' || modifier.isEmpty
          ? 'Continue straight$road'
          : 'Keep $dir$road',
      'merge' => 'Merge$road',
      'on ramp' => 'Take the ramp$road',
      'off ramp' => 'Take the exit$road',
      'fork' => 'At the fork, keep $dir$road',
      'end of road' => 'At the end of the road, turn $dir$road',
      _ => modifier == 'uturn'
          ? 'Make a U-turn$road'
          : (modifier == 'straight' ? 'Continue straight$road' : 'Turn $dir$road'),
    };
  }
}

/// Road route geometry, distance, and travel time between user and a shop.
class ShopRouteResult {
  const ShopRouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    this.isEstimate = false,
    this.steps = const [],
    this.summary = '',
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final bool isEstimate;
  final List<RouteStep> steps;

  /// Main roads used, e.g. "Mall Road, Jail Road".
  final String summary;

  String get formattedDistance => GoldShop.formatDistance(distanceMeters);

  String get formattedDuration => formatDuration(durationSeconds);

  static String formatDuration(double seconds) {
    final mins = (seconds / 60).ceil();
    if (mins < 60) return '${math.max(1, mins)} min';
    final h = mins ~/ 60;
    final rem = mins % 60;
    return rem == 0 ? '$h hr' : '$h hr $rem min';
  }

  /// Expected arrival clock time, e.g. "9:52 PM".
  String arrivalTime([DateTime? now]) {
    final t = (now ?? DateTime.now()).add(Duration(seconds: durationSeconds.round()));
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}';
  }
}

/// Geocoded place suggestion in Pakistan from OpenStreetMap Nominatim.
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.title,
    required this.subtitle,
    required this.latitude,
    required this.longitude,
  });

  final String title;
  final String subtitle;
  final double latitude;
  final double longitude;

  LatLng get point => LatLng(latitude, longitude);
}
