import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:zewar_hisaab/features/shops/navigation_progress.dart';
import 'package:zewar_hisaab/models/gold_shop.dart';

void main() {
  const points = [LatLng(31, 74), LatLng(31.001, 74), LatLng(31.002, 74)];
  NavigationProgress journey() => NavigationProgress(ShopRouteResult(
        points: points,
        distanceMeters: 222,
        durationSeconds: 100,
        steps: [
          for (var i = 0; i < 3; i++)
            RouteStep(
                type: ['depart', 'turn', 'arrive'][i],
                modifier: '',
                roadName: '',
                distanceMeters: i == 2 ? 0 : 111,
                durationSeconds: i == 2 ? 0 : 50,
                location: points[i]),
        ],
      ));

  test('shows upcoming turn and advances even if GPS skips over it', () {
    final p = journey();
    expect(p.update(const LatLng(31.0005, 74)), isTrue);
    expect(p.step, 1);
    expect(p.toTurn, closeTo(55.5, 1));
    expect(p.summary.durationSeconds, closeTo(75, 1));
    expect(p.update(const LatLng(31.0014, 74)), isTrue);
    expect(p.step, 2);
    expect(p.remaining, closeTo(66.6, 1));
    expect(p.toTurn, closeTo(66.6, 1));
  });
  test('rejects off-route positions and ignores small backwards drift', () {
    final p = journey();
    p.update(points[1]);
    expect(p.update(const LatLng(31.001, 74.002)), isFalse);
    p.update(const LatLng(31.0009, 74));
    expect(p.remaining, closeTo(111, 1));
  });
}
