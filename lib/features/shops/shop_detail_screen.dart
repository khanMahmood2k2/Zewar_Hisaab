import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n/app_strings.dart';
import '../../models/gold_shop.dart';
import '../../services/pocketbase_service.dart';
import '../../services/shop_service.dart';
import '../../theme/app_colors.dart';
import '../auth/auth_screen.dart';
import '../bill_check/bill_check_screen.dart';
import 'directions_screen.dart';

class ShopDetailScreen extends StatefulWidget {
  const ShopDetailScreen({
    super.key,
    required this.shop,
    this.userLocation,
  });

  final GoldShop shop;
  final LatLng? userLocation;

  @override
  State<ShopDetailScreen> createState() => _ShopDetailScreenState();
}

class _ShopDetailScreenState extends State<ShopDetailScreen> {
  final _comment = TextEditingController();
  final _mapController = MapController();

  late GoldShop _shop = widget.shop;
  LatLng? _userPoint;
  LatLng? _routeFromPoint;
  String? _routeFromText;
  ShopRouteResult? _route;
  TravelMode _travelMode = TravelMode.driving;
  bool _loadingRoute = false;
  bool _satelliteHeader = false;

  int _selectedRating = 5;
  List<ShopReview> _reviews = [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  late double _avgRating = widget.shop.averageRating;
  late int _reviewCount = widget.shop.reviewCount;

  @override
  void initState() {
    super.initState();
    _userPoint = widget.userLocation;
    _loadReviews();
    if (_userPoint == null) {
      _loadSilentGps();
    }
  }

  @override
  void dispose() {
    _comment.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadSilentGps() async {
    final gps =
        await ShopService.instance.getCurrentLocation(requestPermission: false);
    if (mounted && gps != null) {
      setState(() => _userPoint = gps.point);
    }
  }

  Future<void> _previewRoute({TravelMode? mode}) async {
    final s = AppStrings.of(context);
    final chosen = mode ?? _travelMode;
    setState(() {
      _loadingRoute = true;
      _travelMode = chosen;
    });

    var origin = _userPoint;
    if (origin == null) {
      final gps =
          await ShopService.instance.getCurrentLocation(requestPermission: true);
      if (gps != null && mounted) {
        setState(() => _userPoint = gps.point);
        origin = gps.point;
      }
    }

    if (origin == null) {
      if (mounted) {
        setState(() => _loadingRoute = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.locationUnavailableMsg)),
        );
      }
      return;
    }

    final route = await ShopService.instance.fetchRoute(
      from: origin,
      to: _shop.point,
      mode: chosen,
    );
    if (!mounted) return;
    setState(() {
      _route = route;
      _routeFromPoint = origin;
      _routeFromText = 'Your location';
      _loadingRoute = false;
    });
    if (route.points.length >= 2) {
      try {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(route.points),
            padding: const EdgeInsets.all(34),
            maxZoom: 16.0,
          ),
        );
      } catch (_) {}
    }
  }

  Future<void> _openDirectionsScreen() async {
    final result = await Navigator.push<DirectionsResult>(
      context,
      MaterialPageRoute(
        builder: (_) => DirectionsScreen(
          initialFrom: _routeFromPoint ?? _userPoint,
          initialFromText: _routeFromText ??
              (_userPoint != null ? 'Your location' : null),
          initialTo: _shop.point,
          initialToText: _shop.name,
          userGps: _userPoint != null
              ? UserGpsLocation(
                  latitude: _userPoint!.latitude,
                  longitude: _userPoint!.longitude,
                  accuracyMeters: 10.0,
                )
              : null,
        ),
      ),
    );

    if (result != null && mounted) {
      if (result.startNav) {
        Navigator.of(context).pop(result);
        return;
      }
      setState(() {
        _route = result.route;
        _travelMode = result.mode;
        _routeFromPoint = result.fromLocation;
        _routeFromText = result.fromText;
      });
      if (result.route.points.length >= 2) {
        try {
          _mapController.fitCamera(
            CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(result.route.points),
              padding: const EdgeInsets.all(34),
              maxZoom: 16.0,
            ),
          );
        } catch (_) {}
      }
    }
  }

  Future<void> _copyShopInfo() async {
    final s = AppStrings.of(context);
    final mapsLink =
        'https://www.google.com/maps/search/?api=1&query=${_shop.latitude},${_shop.longitude}';
    final text = [
      _shop.name,
      if (_shop.address.isNotEmpty) _shop.address else _shop.city,
      if (_shop.hasPhone) 'Tel: ${_shop.phone}',
      mapsLink,
    ].join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.copiedAddressMsg)),
    );
  }

  void _recalculateStats() {
    if (_reviews.isEmpty) {
      _avgRating = 0;
      _reviewCount = 0;
      return;
    }
    final sum = _reviews.fold<int>(0, (acc, r) => acc + r.rating);
    _avgRating = sum / _reviews.length;
    _reviewCount = _reviews.length;
  }

  Future<void> _loadReviews() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ShopService.instance.fetchReviews(_shop.id);
      if (!mounted) return;
      setState(() {
        _reviews = list;
        if (list.isNotEmpty) _recalculateStats();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppStrings.of(context).reviewsLoadFailed;
      });
    }
  }

  Future<void> _submitReview() async {
    final s = AppStrings.of(context);
    if (!PocketBaseService.instance.signedIn) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
      );
      if (mounted) setState(() {});
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      // Persist live-discovered OSM shop into PocketBase before linking review.
      final persisted = await ShopService.instance.ensurePersisted(_shop);
      _shop = persisted;

      final created = await ShopService.instance.submitReview(
        shopId: persisted.id,
        rating: _selectedRating,
        comment: _comment.text,
      );
      _comment.clear();
      if (!mounted) return;
      setState(() {
        _reviews.insert(0, created);
        _recalculateStats();
        _selectedRating = 5;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.reviewSubmitted)),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = formatPocketBaseError(e, s));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _deleteReview(ShopReview review) async {
    final s = AppStrings.of(context);
    try {
      await ShopService.instance.deleteReview(review.id);
      if (!mounted) return;
      setState(() {
        _reviews.removeWhere((r) => r.id == review.id);
        _recalculateStats();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.reviewDeleted)),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatPocketBaseError(e, s))),
        );
      }
    }
  }

  String _formatDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  Widget _starsRow(double rating, {double size = 18}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            Icon(
              i <= rating.round()
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              color: AppColors.gold,
              size: size,
            ),
        ],
      );

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool primary = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: primary
                  ? scheme.primary
                  : scheme.primaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: primary ? scheme.onPrimary : scheme.primary,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: primary ? scheme.onPrimary : scheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRatingHistogram(AppStrings s) {
    if (_reviews.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final counts = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    for (final r in _reviews) {
      final k = r.rating.clamp(1, 5);
      counts[k] = (counts[k] ?? 0) + 1;
    }
    final total = _reviews.length;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                _avgRating.toStringAsFixed(1),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              _starsRow(_avgRating, size: 15),
              const SizedBox(height: 2),
              Text(
                s.reviewCountLabel(total),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              children: [
                for (var star = 5; star >= 1; star--)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 14,
                          child: Text(
                            '$star',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (counts[star] ?? 0) / total,
                              minHeight: 7,
                              backgroundColor: scheme.surfaceContainerHighest,
                              color: AppColors.gold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pb = PocketBaseService.instance;
    final shop = _shop;
    final point = shop.point;
    final isDark = theme.brightness == Brightness.dark;

    final tileUrl = _satelliteHeader
        ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
        : (isDark
            ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
            : 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}');
    final useDarkFilter = !_satelliteHeader && isDark;
    final maxNativeZoom = (!_satelliteHeader && isDark) ? 19 : 18;

    final distText = _userPoint == null
        ? null
        : s.awaySuffix(
            GoldShop.formatDistance(
              shop.distanceMetersFrom(
                _userPoint!.latitude,
                _userPoint!.longitude,
              ),
            ),
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(shop.name),
        actions: [
          IconButton(
            tooltip: s.openInGoogleMaps,
            onPressed: () => ShopService.instance.openInGoogleMaps(shop),
            icon: const Icon(Icons.open_in_new_rounded),
          ),
          IconButton(
            tooltip: s.refresh,
            onPressed: _loading ? null : _loadReviews,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          // Interactive Header Map with Satellite toggle + Live Route Polyline
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            height: _route != null ? 255 : 195,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: 15.5,
                  ),
                  children: [
                    TileLayer(
                      key: ValueKey('detail_${_satelliteHeader}_$isDark'),
                      urlTemplate: tileUrl,
                      subdomains: const [],
                      userAgentPackageName: 'com.example.zewar_hisaab',
                      maxNativeZoom: maxNativeZoom,
                      tileBuilder: useDarkFilter ? darkModeTileBuilder : null,
                    ),
                    if (_route != null && _route!.points.length >= 2)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _route!.points,
                            strokeWidth: 5.0,
                            color: const Color(0xFF1A73E8),
                            borderStrokeWidth: 2.0,
                            borderColor: Colors.white,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        if (_route != null &&
                            _routeFromPoint != null &&
                            (_userPoint == null ||
                                GoldShop.haversineMeters(
                                      _routeFromPoint!.latitude,
                                      _routeFromPoint!.longitude,
                                      _userPoint!.latitude,
                                      _userPoint!.longitude,
                                    ) >=
                                    25))
                          Marker(
                            point: _routeFromPoint!,
                            width: 28,
                            height: 28,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.green.shade700,
                                border:
                                    Border.all(color: Colors.white, width: 2.5),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black38,
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.trip_origin_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        if (_userPoint != null)
                          Marker(
                            point: _userPoint!,
                            width: 22,
                            height: 22,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFF1A73E8),
                                border:
                                    Border.all(color: Colors.white, width: 2.5),
                              ),
                            ),
                          ),
                        Marker(
                          point: point,
                          width: 46,
                          height: 46,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: AppColors.maroon,
                            size: 44,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Material(
                    color: scheme.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(10),
                    elevation: 2,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () =>
                          setState(() => _satelliteHeader = !_satelliteHeader),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _satelliteHeader
                                  ? Icons.map_outlined
                                  : Icons.satellite_alt_outlined,
                              size: 16,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _satelliteHeader
                                  ? s.layerModern
                                  : s.layerSatellite,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_route != null)
                  Positioned(
                    left: 10,
                    bottom: 10,
                    right: 10,
                    child: Material(
                      color: scheme.surface.withValues(alpha: 0.95),
                      elevation: 3,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _travelMode == TravelMode.walking
                                  ? Icons.directions_walk_rounded
                                  : Icons.directions_car_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${_route!.formattedDuration} · ${_route!.formattedDistance}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                            SegmentedButton<TravelMode>(
                              showSelectedIcon: false,
                              style: const ButtonStyle(
                                visualDensity: VisualDensity.compact,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              segments: [
                                ButtonSegment(
                                  value: TravelMode.driving,
                                  label: Text(
                                    s.drivingModeLabel,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                                ButtonSegment(
                                  value: TravelMode.walking,
                                  label: Text(
                                    s.walkingModeLabel,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                              selected: {_travelMode},
                              onSelectionChanged: (sel) =>
                                  _previewRoute(mode: sel.first),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Shop overview + Google-Maps quick action bar + histogram
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    shop.name,
                                    style: theme.textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    distText != null
                                        ? '${shop.city} · $distText'
                                        : shop.city,
                                    style: theme.textTheme.labelLarge
                                        ?.copyWith(color: scheme.primary),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.goldTint,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: AppColors.goldDark,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _reviewCount > 0
                                        ? _avgRating.toStringAsFixed(1)
                                        : s.newShopTag,
                                    style: const TextStyle(
                                      color: Color(0xFF3E2D00),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (shop.address.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.place_outlined,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Expanded(child: Text(shop.address)),
                            ],
                          ),
                        ],
                        if (shop.hasPhone) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.phone_outlined,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Expanded(child: Text(shop.phone)),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),

                        // Google Maps-style Action Pills Row
                        Row(
                          children: [
                            _actionButton(
                              icon: Icons.navigation_rounded,
                              label: s.directionsButton,
                              primary: true,
                              onTap: _openDirectionsScreen,
                            ),
                            _actionButton(
                              icon: Icons.route_outlined,
                              label: s.routePreviewButton,
                              onTap: _loadingRoute
                                  ? null
                                  : () => _previewRoute(),
                            ),
                            if (shop.hasPhone)
                              _actionButton(
                                icon: Icons.call_outlined,
                                label: s.callShopButton,
                                onTap: () => ShopService.instance
                                    .callPhone(shop.primaryPhone),
                              ),
                            _actionButton(
                              icon: Icons.receipt_long_outlined,
                              label: s.checkBillButton,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => BillCheckScreen(initialShop: shop.name),
                                ),
                              ),
                            ),
                            _actionButton(
                              icon: Icons.copy_rounded,
                              label: s.copyAddressButton,
                              onTap: _copyShopInfo,
                            ),
                          ],
                        ),

                        _buildRatingHistogram(s),
                      ],
                    ),
                  ),
                ),

                // Rate this shop card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.rateThisShop,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (!pb.signedIn) ...[
                          Text(
                            s.signInToReview,
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: _submitReview,
                            icon: const Icon(Icons.login),
                            label: Text(s.signIn),
                          ),
                        ] else ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var star = 1; star <= 5; star++)
                                IconButton(
                                  onPressed: _submitting
                                      ? null
                                      : () => setState(
                                            () => _selectedRating = star,
                                          ),
                                  icon: Icon(
                                    star <= _selectedRating
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    color: AppColors.gold,
                                    size: 34,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _comment,
                            maxLines: 3,
                            maxLength: 500,
                            decoration: InputDecoration(
                              hintText: s.writeReviewHint,
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: _submitting ? null : _submitReview,
                            icon: _submitting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.rate_review_outlined),
                            label: Text(s.submitReviewButton),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _error!,
                    style: TextStyle(color: scheme.error),
                  ),
                ],

                const SizedBox(height: 10),
                Text(
                  s.reviewsHeading,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_reviews.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(child: Text(s.noReviewsYet)),
                    ),
                  )
                else
                  for (final review in _reviews)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: scheme.primaryContainer,
                                  child: Text(
                                    review.reviewerName.isNotEmpty
                                        ? review.reviewerName[0].toUpperCase()
                                        : '?',
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        review.reviewerName,
                                        style: theme.textTheme.titleSmall,
                                      ),
                                      Text(
                                        _formatDate(review.createdAt),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                _starsRow(review.rating.toDouble(), size: 16),
                                if (pb.userId != null &&
                                    pb.userId == review.reviewerId)
                                  IconButton(
                                    tooltip: s.delete,
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                    ),
                                    onPressed: () => _deleteReview(review),
                                  ),
                              ],
                            ),
                            if (review.comment.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(review.comment),
                            ],
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
