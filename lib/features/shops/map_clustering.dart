import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../../models/gold_shop.dart';

/// Represents either a single shop marker or a spatial cluster of nearby shops
/// at the current map zoom level.
class MapClusterNode {
  const MapClusterNode({
    required this.center,
    required this.shops,
  });

  final LatLng center;
  final List<GoldShop> shops;

  bool get isCluster => shops.length > 1;
  GoldShop get singleShop => shops.first;
  int get count => shops.length;

  double get bestRating {
    var best = 0.0;
    for (final s in shops) {
      if (s.averageRating > best) best = s.averageRating;
    }
    return best;
  }
}

/// Pure Web-Mercator screen-space clustering so hundreds of pins render
/// smoothly without overlapping badges when zoomed out.
abstract final class MapClusterer {
  static ({double x, double y}) _project(double lat, double lng, double zoom) {
    final scale = 256.0 * math.pow(2.0, zoom);
    final x = (lng + 180.0) / 360.0 * scale;
    final sinLat = math.sin(lat.clamp(-85.0, 85.0) * math.pi / 180.0);
    final y =
        (0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi)) * scale;
    return (x: x, y: y);
  }

  /// Groups nearby [shops] whose projected screen positions fall within
  /// [clusterRadiusPx] pixels at [zoom].
  ///
  /// Above [unclusterZoom] (street level), every shop is returned individually.
  /// [selectedShopId] is always kept unclustered so its active pin stays visible.
  static List<MapClusterNode> cluster(
    List<GoldShop> shops,
    double zoom, {
    String? selectedShopId,
    double clusterRadiusPx = 54.0,
    double unclusterZoom = 15.0,
  }) {
    if (shops.isEmpty) return const [];
    if (zoom >= unclusterZoom) {
      return [
        for (final s in shops) MapClusterNode(center: s.point, shops: [s]),
      ];
    }

    final radiusSq = clusterRadiusPx * clusterRadiusPx;
    final accumulators = <_ClusterAcc>[];
    MapClusterNode? pinnedSelected;

    for (final shop in shops) {
      if (selectedShopId != null && shop.id == selectedShopId) {
        pinnedSelected = MapClusterNode(center: shop.point, shops: [shop]);
        continue;
      }

      final p = _project(shop.latitude, shop.longitude, zoom);
      _ClusterAcc? nearest;
      var bestDistSq = radiusSq;

      for (final acc in accumulators) {
        final dx = p.x - acc.px;
        final dy = p.y - acc.py;
        final dSq = dx * dx + dy * dy;
        if (dSq <= bestDistSq) {
          bestDistSq = dSq;
          nearest = acc;
        }
      }

      if (nearest != null) {
        nearest.add(shop, p.x, p.y);
      } else {
        accumulators.add(_ClusterAcc(shop, p.x, p.y));
      }
    }

    final nodes = [
      for (final acc in accumulators) acc.toNode(),
      if (pinnedSelected != null) pinnedSelected,
    ];
    return nodes;
  }
}

class _ClusterAcc {
  _ClusterAcc(GoldShop first, this.px, this.py)
      : sumLat = first.latitude,
        sumLng = first.longitude,
        shops = [first];

  double px;
  double py;
  double sumLat;
  double sumLng;
  final List<GoldShop> shops;

  void add(GoldShop shop, double x, double y) {
    final n = shops.length;
    px = (px * n + x) / (n + 1);
    py = (py * n + y) / (n + 1);
    sumLat += shop.latitude;
    sumLng += shop.longitude;
    shops.add(shop);
  }

  MapClusterNode toNode() => MapClusterNode(
        center: LatLng(sumLat / shops.length, sumLng / shops.length),
        shops: List<GoldShop>.unmodifiable(shops),
      );
}
