import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../../models/gold_shop.dart';

/// Project GPS fixes onto the full road geometry. OSRM step distances describe
/// the road *after* each maneuver, so the next instruction is at its end.
class NavigationProgress {
  NavigationProgress(this.route) {
    for (var i = 1; i < route.points.length; i++) {
      final a = route.points[i - 1], b = route.points[i];
      offsets.add(offsets.last +
          GoldShop.haversineMeters(
              a.latitude, a.longitude, b.latitude, b.longitude));
    }
  }

  final ShopRouteResult route;
  final offsets = <double>[0];
  double traveled = 0;
  double toTurn = 0;
  int step = 0;
  double get remaining => math.max(0, route.distanceMeters - traveled);

  ShopRouteResult get summary => ShopRouteResult(
        points: route.points,
        distanceMeters: remaining,
        durationSeconds: route.durationSeconds *
            remaining /
            math.max(1, route.distanceMeters),
      );

  bool update(LatLng fix) {
    const scale = 111195.0;
    final longitudeScale = scale * math.cos(fix.latitude * math.pi / 180);
    var best = double.infinity;
    var offset = 0.0;
    for (var i = 1; i < route.points.length; i++) {
      if (offsets[i] < traveled - 45) continue;
      final a = route.points[i - 1], b = route.points[i];
      final x = (a.longitude - fix.longitude) * longitudeScale;
      final y = (a.latitude - fix.latitude) * scale;
      final dx = (b.longitude - a.longitude) * longitudeScale;
      final dy = (b.latitude - a.latitude) * scale;
      final len2 = dx * dx + dy * dy;
      if (len2 == 0) continue;
      final t = (-(x * dx + y * dy) / len2).clamp(0.0, 1.0);
      final ex = x + t * dx, ey = y + t * dy;
      final distance2 = ex * ex + ey * ey;
      if (distance2 < best) {
        best = distance2;
        offset = offsets[i - 1] + t * (offsets[i] - offsets[i - 1]);
      }
    }
    if (best > 50 * 50) return false;
    traveled = math.max(traveled, offset * route.distanceMeters / offsets.last);
    var at = 0.0;
    for (var i = 0; i < route.steps.length; i++) {
      step = i;
      toTurn = math.max(0, at - traveled);
      if (toTurn > 4) break;
      at += route.steps[i].distanceMeters;
    }
    return true;
  }
}
