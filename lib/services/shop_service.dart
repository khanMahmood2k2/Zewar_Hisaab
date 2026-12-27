import 'dart:convert';
import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/gold_shop.dart';
import 'pocketbase_service.dart';
import 'shop_catalog.dart';

enum TravelMode { driving, cycling, walking }

class UserGpsLocation {
  const UserGpsLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    this.heading,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;

  /// Direction of travel / heading in degrees clockwise from true north (0..360).
  final double? heading;

  LatLng get point => LatLng(latitude, longitude);
}

/// Fetches and manages gold shops, user reviews, GPS positioning, OSRM road
/// routing, Nominatim geocoding, and live Overpass area discovery.
class ShopService {
  ShopService._();
  static final instance = ShopService._();

  static const _shopsCacheKey = 'cached_gold_shops';
  static const _osmUserAgent = 'ZewarHisaab/1.0 (https://zewar-hisaab-api.fly.dev)';

  /// Default Pakistani cities with approximate center coordinates.
  static const Map<String, ({double lat, double lng, double zoom})> cityCenters = {
    'All': (lat: 30.0, lng: 70.6, zoom: 5.25),
    'Lahore': (lat: 31.5497, lng: 74.3436, zoom: 12.4),
    'Karachi': (lat: 24.8607, lng: 67.0300, zoom: 12.2),
    'Islamabad': (lat: 33.7077, lng: 73.0400, zoom: 12.6),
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

  /// Returns the closest supported Pakistani city name for `(lat, lng)`.
  static String nearestCityName(double lat, double lng) {
    var bestCity = 'Lahore';
    var bestDist = double.infinity;
    for (final entry in cityCenters.entries) {
      if (entry.key == 'All') continue;
      final d = GoldShop.haversineMeters(
        lat,
        lng,
        entry.value.lat,
        entry.value.lng,
      );
      if (d < bestDist) {
        bestDist = d;
        bestCity = entry.key;
      }
    }
    return bestCity;
  }

  /// Requests permission (if [requestPermission] is true) and returns the
  /// device's current GPS position with accuracy in meters, or `null`.
  Future<UserGpsLocation?> getCurrentLocation({
    bool requestPermission = true,
  }) async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
        return UserGpsLocation(
          latitude: pos.latitude,
          longitude: pos.longitude,
          accuracyMeters: pos.accuracy,
          heading: (pos.heading.isFinite &&
                  pos.heading >= 0 &&
                  pos.heading <= 360 &&
                  (pos.heading > 0 || pos.speed >= 0.5))
              ? pos.heading
              : null,
        );
      } catch (_) {
        final last = await Geolocator.getLastKnownPosition();
        if (last == null) return null;
        return UserGpsLocation(
          latitude: last.latitude,
          longitude: last.longitude,
          accuracyMeters: last.accuracy,
          heading: (last.heading.isFinite &&
                  last.heading >= 0 &&
                  last.heading <= 360 &&
                  (last.heading > 0 || last.speed >= 0.5))
              ? last.heading
              : null,
        );
      }
    } catch (_) {
      return null;
    }
  }

  /// Pakistani city traffic is far slower than OSRM's free-flow car speeds.
  /// This factor brings car ETAs close to what Google Maps shows on a
  /// typical day in Lahore / Karachi / Islamabad.
  static const double cityTrafficFactor = 1.55;

  /// Fetches the fastest route (with turn-by-turn steps) from OSRM.
  Future<ShopRouteResult> fetchRoute({
    required LatLng from,
    required LatLng to,
    TravelMode mode = TravelMode.driving,
  }) async {
    final routes = await fetchRoutes(from: from, to: to, mode: mode);
    return routes.first;
  }

  /// Fetches up to 3 route alternatives with turn-by-turn steps for car,
  /// bike, or foot using the free FOSSGIS OSRM servers (OpenStreetMap
  /// Germany), falling back to the OSRM demo server and finally to an
  /// offline geodesic estimate. Never returns an empty list.
  Future<List<ShopRouteResult>> fetchRoutes({
    required LatLng from,
    required LatLng to,
    TravelMode mode = TravelMode.driving,
  }) async {
    final coords =
        '${from.longitude},${from.latitude};${to.longitude},${to.latitude}';
    const query =
        '?overview=full&geometries=geojson&steps=true&alternatives=3';
    final fossgisProfile = switch (mode) {
      TravelMode.driving => 'routed-car',
      TravelMode.cycling => 'routed-bike',
      TravelMode.walking => 'routed-foot',
    };
    final urls = [
      'https://routing.openstreetmap.de/$fossgisProfile/route/v1/driving/$coords$query',
      if (mode == TravelMode.driving)
        'https://router.project-osrm.org/route/v1/driving/$coords$query',
    ];

    for (final url in urls) {
      try {
        final res = await http.get(
          Uri.parse(url),
          headers: const {'User-Agent': _osmUserAgent},
        ).timeout(const Duration(seconds: 10));
        if (res.statusCode != 200) continue;
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['code'] != 'Ok') continue;
        final routes = (json['routes'] as List?) ?? const [];
        final parsed = [
          for (final r in routes)
            if (r is Map<String, dynamic>) _parseOsrmRoute(r, mode),
        ].whereType<ShopRouteResult>().toList();
        if (parsed.isNotEmpty) {
          parsed.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
          return parsed;
        }
      } catch (_) {
        continue;
      }
    }

    // Offline / fallback geodesic estimate (1.28x straight-line road factor).
    final straight = GoldShop.haversineMeters(
      from.latitude,
      from.longitude,
      to.latitude,
      to.longitude,
    );
    final estMeters = straight * 1.28;
    final speedMps = switch (mode) {
      TravelMode.driving => 6.5, // ~23 km/h city traffic
      TravelMode.cycling => 4.2,
      TravelMode.walking => 1.33,
    };
    return [
      ShopRouteResult(
        points: [from, to],
        distanceMeters: estMeters,
        durationSeconds: estMeters / speedMps,
        isEstimate: true,
      ),
    ];
  }

  ShopRouteResult? _parseOsrmRoute(Map<String, dynamic> r, TravelMode mode) {
    final geometry = r['geometry'] as Map<String, dynamic>?;
    final coords = geometry?['coordinates'] as List?;
    if (coords == null || coords.length < 2) return null;
    final pts = [
      for (final c in coords)
        if (c is List && c.length >= 2)
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
    ];

    final steps = <RouteStep>[];
    final roadCounts = <String, double>{};
    for (final leg in (r['legs'] as List?) ?? const []) {
      if (leg is! Map<String, dynamic>) continue;
      for (final st in (leg['steps'] as List?) ?? const []) {
        if (st is! Map<String, dynamic>) continue;
        final man = (st['maneuver'] as Map<String, dynamic>?) ?? const {};
        final loc = man['location'] as List?;
        final name = ((st['name'] as String?) ?? '').trim();
        final dist = (st['distance'] as num?)?.toDouble() ?? 0;
        final type = (man['type'] as String?) ?? 'turn';
        final modifier = (man['modifier'] as String?) ?? '';
        // Skip zero-length "notification" steps except arrive.
        if (type != 'arrive' && type != 'depart' && dist < 1 && name.isEmpty) {
          continue;
        }
        if (name.isNotEmpty) {
          roadCounts[name] = (roadCounts[name] ?? 0) + dist;
        }
        var dur = (st['duration'] as num?)?.toDouble() ?? 0;
        if (mode == TravelMode.driving) dur *= cityTrafficFactor;
        steps.add(
          RouteStep(
            type: type,
            modifier: modifier,
            roadName: name,
            distanceMeters: dist,
            durationSeconds: dur,
            location: loc != null && loc.length >= 2
                ? LatLng(
                    (loc[1] as num).toDouble(),
                    (loc[0] as num).toDouble(),
                  )
                : pts.first,
            exit: (man['exit'] as num?)?.toInt(),
          ),
        );
      }
    }

    final distM = (r['distance'] as num).toDouble();
    var durS = (r['duration'] as num).toDouble();
    if (mode == TravelMode.driving) durS *= cityTrafficFactor;
    if (mode == TravelMode.walking) durS = math.max(durS, distM / 1.4);

    final topRoads = roadCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ShopRouteResult(
      points: pts,
      distanceMeters: distM,
      durationSeconds: durS,
      steps: steps,
      summary: topRoads.take(2).map((e) => e.key).join(', '),
    );
  }

  /// Searches streets, bazaars, plazas, and neighbourhoods in Pakistan via
  /// OpenStreetMap Nominatim so users can jump anywhere accurately.
  Future<List<PlaceSuggestion>> searchPlacesInPakistan(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return const [];
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': trimmed,
      'format': 'jsonv2',
      'countrycodes': 'pk',
      'addressdetails': '1',
      'limit': '5',
    });
    try {
      final res = await http.get(
        uri,
        headers: const {
          'User-Agent': _osmUserAgent,
          'Accept-Language': 'en',
        },
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];
      final list = jsonDecode(res.body) as List;
      return [
        for (final item in list)
          if (item is Map<String, dynamic> &&
              item['lat'] != null &&
              item['lon'] != null)
            _parsePlace(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  PlaceSuggestion _parsePlace(Map<String, dynamic> item) {
    final display = (item['display_name'] as String?) ?? '';
    final parts = display
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final title = (item['name'] as String?)?.trim().isNotEmpty == true
        ? (item['name'] as String).trim()
        : (parts.isNotEmpty ? parts.first : 'Location');
    final subtitle = parts.length > 1
        ? parts.skip(1).take(3).join(', ')
        : display;
    return PlaceSuggestion(
      title: title,
      subtitle: subtitle,
      latitude: double.tryParse(item['lat'].toString()) ?? 0,
      longitude: double.tryParse(item['lon'].toString()) ?? 0,
    );
  }

  /// Reverse-geocodes `(lat, lng)` into a readable Pakistani street/bazaar
  /// address and detected city name when placing a new shop pin.
  Future<({String address, String city})> reverseGeocode(
    double lat,
    double lng,
  ) async {
    final fallbackCity = nearestCityName(lat, lng);
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': lat.toStringAsFixed(6),
      'lon': lng.toStringAsFixed(6),
      'format': 'jsonv2',
      'zoom': '18',
      'addressdetails': '1',
    });
    try {
      final res = await http.get(
        uri,
        headers: const {
          'User-Agent': _osmUserAgent,
          'Accept-Language': 'en',
        },
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final addr = (json['address'] as Map<String, dynamic>?) ?? const {};
        final road = (addr['road'] ??
                addr['pedestrian'] ??
                addr['commercial'] ??
                addr['retail'] ??
                addr['Avenue'] ??
                '')
            .toString()
            .trim();
        final suburb = (addr['suburb'] ??
                addr['neighbourhood'] ??
                addr['quarter'] ??
                addr['city_district'] ??
                '')
            .toString()
            .trim();
        final rawCity = (addr['city'] ??
                addr['town'] ??
                addr['municipality'] ??
                addr['county'] ??
                '')
            .toString()
            .trim();

        String matchedCity = fallbackCity;
        for (final known in cityCenters.keys) {
          if (known == 'All') continue;
          if (rawCity.toLowerCase().contains(known.toLowerCase())) {
            matchedCity = known;
            break;
          }
        }

        final pieces = [
          if ((json['name'] as String?)?.trim().isNotEmpty == true)
            (json['name'] as String).trim(),
          if (road.isNotEmpty) road,
          if (suburb.isNotEmpty) suburb,
        ];
        final seen = <String>{};
        final deduped = [
          for (final p in pieces)
            if (seen.add(p.toLowerCase())) p,
        ];
        final formatted = deduped.isNotEmpty
            ? deduped.join(', ')
            : ((json['display_name'] as String?)
                    ?.split(',')
                    .take(3)
                    .map((s) => s.trim())
                    .join(', ') ??
                '');
        return (address: formatted, city: matchedCity);
      }
    } catch (_) {}
    return (address: '', city: fallbackCity);
  }

  /// Queries OpenStreetMap Overpass live within [radiusMeters] around
  /// [center] so users can discover real mapped jewellery shops in ANY area.
  Future<List<GoldShop>> discoverNearbyOsmShops(
    LatLng center, {
    int radiusMeters = 3000,
    List<GoldShop> existing = const [],
  }) async {
    final lat = center.latitude.toStringAsFixed(5);
    final lng = center.longitude.toStringAsFixed(5);
    final area = 'around:$radiusMeters,$lat,$lng';
    return _runOverpassShopQuery(area, existing, limit: 80);
  }

  /// Loads every mapped jewellery / gold / goldsmith shop inside the visible
  /// map rectangle, so shops keep appearing as the user pans (like Google
  /// Maps). Bounds are `south, west, north, east`.
  Future<List<GoldShop>> discoverShopsInBounds({
    required double south,
    required double west,
    required double north,
    required double east,
    List<GoldShop> existing = const [],
  }) {
    String f(double v) => v.toStringAsFixed(4);
    return _runOverpassShopQuery(
      '${f(south)},${f(west)},${f(north)},${f(east)}',
      existing,
      limit: 150,
    );
  }

  Future<List<GoldShop>> _runOverpassShopQuery(
    String area,
    List<GoldShop> existing, {
    int limit = 80,
  }) async {
    // Wider net than just shop=jewelry: also gold/silver dealers, goldsmith
    // craftsmen, and any shop whose name says jeweller/zewar/sarafa/gold.
    const nameRx = 'jewel|zewar|sarafa|sonar|goldsmith|gold';
    final query = '[out:json][timeout:20];('
        'nwr["shop"="jewelry"]($area);'
        'nwr["shop"="gold"]($area);'
        'nwr["shop"="gold_buyer"]($area);'
        'nwr["craft"~"jeweller|goldsmith"]($area);'
        'nwr["shop"]["name"~"$nameRx",i]($area);'
        ');out center $limit;';

    const endpoints = [
      'https://overpass-api.de/api/interpreter',
      'https://overpass.kumi.systems/api/interpreter',
    ];

    for (final endpoint in endpoints) {
      try {
        final res = await http.post(
          Uri.parse(endpoint),
          headers: const {'User-Agent': _osmUserAgent},
          body: {'data': query},
        ).timeout(const Duration(seconds: 15));
        if (res.statusCode != 200) continue;

        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final elements = (data['elements'] as List?) ?? const [];
        final discovered = <GoldShop>[];

        for (final el in elements) {
          if (el is! Map<String, dynamic>) continue;
          final tags = (el['tags'] as Map<String, dynamic>?) ?? const {};
          final name =
              ((tags['name'] ?? tags['name:en'])?.toString() ?? '').trim();
          if (name.length < 2) continue;

          final elLat = (el['lat'] as num?)?.toDouble() ??
              ((el['center'] as Map?)?['lat'] as num?)?.toDouble();
          final elLon = (el['lon'] as num?)?.toDouble() ??
              ((el['center'] as Map?)?['lon'] as num?)?.toDouble();
          if (elLat == null || elLon == null) continue;

          // Skip if already present within 120m with same normalized name.
          final normName =
              name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
          final isDup = [...existing, ...discovered].any((s) {
            final d = GoldShop.haversineMeters(
              elLat,
              elLon,
              s.latitude,
              s.longitude,
            );
            if (d < 30) return true;
            final sNorm =
                s.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
            return d < 150 && (sNorm == normName);
          });
          if (isDup) continue;

          final city = (tags['addr:city']?.toString().trim().isNotEmpty == true)
              ? tags['addr:city'].toString().trim()
              : nearestCityName(elLat, elLon);
          final addrParts = [
            tags['addr:housenumber']?.toString().trim() ?? '',
            tags['addr:street']?.toString().trim() ?? '',
            tags['addr:suburb']?.toString().trim() ?? '',
          ].where((p) => p.isNotEmpty).toList();
          final phone = (tags['phone'] ??
                  tags['contact:phone'] ??
                  tags['mobile'] ??
                  '')
              .toString()
              .trim();

          discovered.add(
            GoldShop(
              id: 'osm_${el['type']}_${el['id']}',
              name: name,
              city: city,
              address: addrParts.isEmpty ? city : addrParts.join(', '),
              latitude: elLat,
              longitude: elLon,
              phone: phone,
              isLiveDiscovered: true,
            ),
          );
        }
        return discovered;
      } catch (_) {
        continue;
      }
    }
    return const [];
  }

  /// Opens turn-by-turn directions to [shop] in Google Maps (or browser fallback).
  Future<bool> openGoogleMapsDirections(
    GoldShop shop, {
    LatLng? origin,
    TravelMode mode = TravelMode.driving,
  }) async {
    final travelMode = switch (mode) {
      TravelMode.driving => 'driving',
      TravelMode.cycling => 'bicycling',
      TravelMode.walking => 'walking',
    };
    final params = <String, String>{
      'api': '1',
      'destination': '${shop.latitude},${shop.longitude}',
      'travelmode': travelMode,
      if (origin != null) 'origin': '${origin.latitude},${origin.longitude}',
    };
    final uri = Uri.https('www.google.com', '/maps/dir/', params);
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Opens the shop pin directly in Google Maps.
  Future<bool> openInGoogleMaps(GoldShop shop) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${shop.latitude},${shop.longitude}',
    });
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Opens the phone dialer for [phone].
  Future<bool> callPhone(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return false;
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      return await launchUrl(uri);
    } catch (_) {
      return false;
    }
  }

  /// Fetches shops along with their aggregated star ratings and review counts.
  Future<({List<GoldShop> shops, bool fromServer})> fetchShops() async {
    final prefs = await SharedPreferences.getInstance();
    final pb = PocketBaseService.instance.pb;

    try {
      final shopRecords = await pb
          .collection('gold_shops')
          .getFullList(
            sort: 'name,id',
            fields: 'id,name,city,address,latitude,longitude,phone,added_by',
          )
          .timeout(const Duration(seconds: 18));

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
      final catalog = await ShopCatalog.load();
      return (shops: [..._fallbackShops, ...catalog.shops], fromServer: false);
    }
  }

  /// Fetches all user reviews for a specific shop, newest first.
  Future<List<ShopReview>> fetchReviews(String shopId) async {
    if (shopId.startsWith('osm_') || shopId.startsWith('seed_')) {
      return const [];
    }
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

  /// Ensures a live-discovered OSM shop is persisted to PocketBase `gold_shops`
  /// before attaching a user review to it.
  Future<GoldShop> ensurePersisted(GoldShop shop) async {
    if (!shop.id.startsWith('osm_') && !shop.id.startsWith('seed_')) {
      return shop;
    }
    return addShop(
      name: shop.name,
      city: shop.city,
      address: shop.address,
      latitude: shop.latitude,
      longitude: shop.longitude,
      phone: shop.phone,
    );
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
