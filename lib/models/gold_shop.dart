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

  bool get hasRatings => reviewCount > 0;

  GoldShop copyWith({
    double? averageRating,
    int? reviewCount,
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
