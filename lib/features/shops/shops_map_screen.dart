import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'navigation_progress.dart';
import 'dart:math' as math;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import '../../l10n/app_strings.dart';
import '../../models/gold_shop.dart';
import '../../services/pocketbase_service.dart';
import '../../services/shop_service.dart';
import '../../theme/app_colors.dart';
import '../auth/auth_screen.dart';
import 'directions_screen.dart';
import 'map_clustering.dart';
import 'shop_detail_screen.dart';
import 'shop_discovery.dart';
import 'shop_city_picker.dart';
import '../../services/shop_catalog.dart';

import 'map_tiles.dart';
import 'shop_preview.dart';

enum ShopSortMode { nearest, topRated }

class ShopsMapScreen extends StatefulWidget {
  const ShopsMapScreen({super.key});

  @override
  State<ShopsMapScreen> createState() => _ShopsMapScreenState();
}

class _ShopsMapScreenState extends State<ShopsMapScreen>
    with TickerProviderStateMixin {
  final _mapController = MapController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  late final PageController _carouselController =
      PageController(viewportFraction: 0.94);
  bool _collapsed = false;
  double _lastClusterZoom = 5.25;

  List<GoldShop> _allShops = [];
  List<PlaceSuggestion> _placeSuggestions = [];
  Timer? _placeDebounce;
  Timer? _reverseGeocodeDebounce;
  AnimationController? _cameraAnim;

  String _selectedCity = 'All';
  ShopSortMode _sortMode = ShopSortMode.nearest;
  final _saved = SavedShops();
  bool _savedOnly = false;
  bool _saving = true;
  int _radiusKm = 0;
  LatLng? _radiusCenter;

  Future<void> _bookmarks([GoldShop? shop]) async {
    try {
      if (shop == null) {
        await _saved.load();
      } else {
        setState(() => _saving = true);
        await _saved.toggle(shop);
      }
    } catch (_) {
      if (mounted) {
        final ur = Localizations.localeOf(context).languageCode == 'ur';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ur
              ? 'محفوظ دکانوں تک رسائی نہیں ہو سکی'
              : 'Could not access saved shops'),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _bookmark(GoldShop shop) {
    final ur = Localizations.localeOf(context).languageCode == 'ur';
    final saved = _saved.contains(shop);
    return IconButton(
      tooltip: saved
          ? (ur ? 'محفوظ فہرست سے ہٹائیں' : 'Remove from saved')
          : (ur ? 'دکان محفوظ کریں' : 'Save shop'),
      icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
      color: Theme.of(context).colorScheme.primary,
      onPressed: _saving ? null : () => _bookmarks(shop),
    );
  }

  bool _onlyFourPlus = false;
  bool _onlyWithPhone = false;
  MapLayerStyle? _layerOverride;

  UserGpsLocation? _userGps;
  double? _userHeading;
  bool _locatingGps = false;

  GoldShop? _selectedShop;
  ShopRouteResult? _activeRoute;
  GoldShop? _routeTargetShop;
  LatLng? _routeFromPoint;
  String? _routeFromText;
  String? _routeToText;
  TravelMode _travelMode = TravelMode.driving;
  bool _loadingRoute = false;

  // Live turn-by-turn navigation state
  bool _isNavigating = false;
  ShopRouteResult? _navRoute;
  int _currentNavStepIndex = 0;
  TravelMode _navTravelMode = TravelMode.driving;
  String _navToText = '';
  LatLng? _navDestinationPoint;
  bool _userPannedAwayFromNav = false;
  StreamSubscription<Position>? _positions;
  NavigationProgress? _progress;
  String? _navStatus;
  int _journey = 0;
  bool _rerouting = false;
  DateTime? _lastRetry;

  // Auto-scan as map moves
  final bool _autoScanOnPan = true;
  Timer? _autoScanDebounceTimer;

  bool _loading = true;
  bool _fromServer = true;
  bool _showList = false;
  bool _showScanAreaPill = false;
  bool _scanningArea = false;

  // Precision crosshair add-shop state.
  bool _pickingLocation = false;
  bool _reverseGeocoding = false;
  String _detectedAddress = '';
  String _detectedCity = 'Lahore';

  LatLng _cameraCenter = const LatLng(30.0, 70.6);
  double _currentZoom = 5.25;
  double _cameraRotation = 0.0;

  @override
  void initState() {
    super.initState();
    _bookmarks();
    _loadShops();
    _initSilentGps();
  }

  @override
  void dispose() {
    _placeDebounce?.cancel();
    _reverseGeocodeDebounce?.cancel();
    _autoScanDebounceTimer?.cancel();
    _positions?.cancel();
    _cameraAnim?.dispose();
    _carouselController.dispose();
    _search.dispose();
    _searchFocus.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _initSilentGps() async {
    final loc =
        await ShopService.instance.getCurrentLocation(requestPermission: false);
    if (!mounted || loc == null || _isNavigating) return;
    final untouched = _selectedCity == 'All' &&
        !_showList &&
        !_pickingLocation &&
        _search.text.isEmpty &&
        _currentZoom == 5.25;
    setState(() {
      _userGps = loc;
      if (loc.heading != null) _userHeading = loc.heading;
      if (untouched) _selectedShop = _filteredShops.firstOrNull;
    });
    if (untouched) _animateMapTo(loc.point, 13.4);
  }

  Future<void> _goToMyLocation() async {
    final s = AppStrings.of(context);
    setState(() => _locatingGps = true);
    final loc =
        await ShopService.instance.getCurrentLocation(requestPermission: true);
    if (!mounted) return;
    setState(() => _locatingGps = false);

    if (loc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.locationUnavailableMsg)),
      );
      return;
    }

    setState(() {
      _userGps = loc;
      _selectedCity = 'All';
      _sortMode = ShopSortMode.nearest;
    });
    _animateMapTo(loc.point, math.max(_currentZoom, 14.2));
    if (_pickingLocation) {
      _triggerReverseGeocode(loc.point);
    }
  }

  void _animateMapTo(
    LatLng dest,
    double destZoom, {
    double? destRotation,
  }) {
    try {
      _cameraAnim?.dispose();
      final startCenter = _cameraCenter;
      final startZoom = _currentZoom;
      final startRot = _cameraRotation;
      final targetRot = destRotation ?? startRot;

      final controller = AnimationController(
        duration: const Duration(milliseconds: 420),
        vsync: this,
      );
      _cameraAnim = controller;
      final curve =
          CurvedAnimation(parent: controller, curve: Curves.easeOutCubic);

      controller.addListener(() {
        final t = curve.value;
        final lat =
            startCenter.latitude + (dest.latitude - startCenter.latitude) * t;
        final lng = startCenter.longitude +
            (dest.longitude - startCenter.longitude) * t;
        final z = startZoom + (destZoom - startZoom) * t;
        final rot = startRot + (targetRot - startRot) * t;
        try {
          _mapController.moveAndRotate(LatLng(lat, lng), z, rot);
        } catch (_) {}
      });
      controller.forward();
    } catch (_) {
      try {
        _mapController.move(dest, destZoom);
      } catch (_) {}
    }
  }

  Future<void> _loadShops() async {
    setState(() => _loading = true);
    final res = await ShopService.instance.fetchShops();
    if (!mounted) return;
    setState(() {
      // Preserve any live-discovered OSM shops from this session.
      final liveExtras = _allShops.where((s) => s.isLiveDiscovered).toList();
      final merged = List<GoldShop>.from(res.shops);
      for (final extra in liveExtras) {
        final exists = merged.any(
          (m) =>
              GoldShop.haversineMeters(
                m.latitude,
                m.longitude,
                extra.latitude,
                extra.longitude,
              ) <
              40,
        );
        if (!exists) merged.add(extra);
      }
      _allShops = merged;
      _fromServer = res.fromServer;
      _loading = false;
      final visible = _filteredShops;
      if (_selectedShop == null && visible.isNotEmpty) {
        _selectedShop = visible.first;
      }
    });
  }

  LatLng get _referenceOrigin => _userGps?.point ?? _cameraCenter;

  List<GoldShop> get _filteredShops {
    final search =
        ShopSearch(_search.text, center: _radiusCenter, radiusKm: _radiusKm);
    final ref = _radiusCenter ?? _referenceOrigin;
    final source = _savedOnly ? _saved.resolve(_allShops) : _allShops;
    final filtered = source.where((shop) {
      if (_selectedCity != 'All' &&
          shop.city.toLowerCase() != _selectedCity.toLowerCase()) {
        return false;
      }
      if (_onlyFourPlus && (!shop.hasRatings || shop.averageRating < 4.0)) {
        return false;
      }
      if (_onlyWithPhone && !shop.hasPhone) {
        return false;
      }
      return search.matches(shop);
    }).toList();

    final distances = {
      for (final shop in filtered)
        shop: shop.distanceMetersFrom(ref.latitude, ref.longitude),
    };
    filtered.sort((a, b) {
      if (_sortMode == ShopSortMode.topRated) {
        final byRating = b.averageRating.compareTo(a.averageRating);
        if (byRating != 0) return byRating;
        final byReviews = b.reviewCount.compareTo(a.reviewCount);
        if (byReviews != 0) return byReviews;
      }
      return distances[a]!.compareTo(distances[b]!);
    });

    return filtered;
  }

  void _resetFilters() {
    _search.clear();
    _searchFocus.unfocus();
    _placeDebounce?.cancel();
    setState(() {
      _placeSuggestions = [];
      _selectedCity = 'All';
      _radiusCenter = null;
      _radiusKm = 0;
      _savedOnly = _onlyFourPlus = _onlyWithPhone = false;
      _collapsed = false;
    });
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _placeDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.length < 3) {
      if (_placeSuggestions.isNotEmpty) {
        setState(() => _placeSuggestions = const []);
      }
      return;
    }
    _placeDebounce = Timer(const Duration(milliseconds: 380), () async {
      final places = await ShopService.instance.searchPlacesInPakistan(trimmed);
      if (!mounted) return;
      if (_search.text.trim() == trimmed) {
        setState(() => _placeSuggestions = places);
      }
    });
  }

  void _jumpToPlace(PlaceSuggestion place) {
    _searchFocus.unfocus();
    setState(() {
      _placeSuggestions = const [];
      _selectedCity = 'All';
      _search.clear();
      _showList = false;
      _showScanAreaPill = true;
    });
    _animateMapTo(place.point, 14.5);
  }

  Future<void> _pickCity() async {
    _searchFocus.unfocus();
    final city = await pickShopCity(context, _allShops, _selectedCity);
    if (mounted && city != null) _selectCity(city);
  }

  Future<void> _showShopSources() async {
    final catalog = await ShopCatalog.load();
    if (!mounted) return;
    final ur = Localizations.localeOf(context).languageCode == 'ur';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(ur ? 'دکانوں کے ڈیٹا کے ذرائع' : 'Shop data sources'),
        content: SingleChildScrollView(child: SelectableText(catalog.credits)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
        ],
      ),
    );
  }

  void _selectCity(String city) {
    final center = ShopService.cityCenters[city];
    setState(() {
      _selectedCity = city;
      _radiusCenter = null;
      _radiusKm = 0;
      _showScanAreaPill = false;
    });
    final visible = _filteredShops;
    if (visible.isNotEmpty) {
      setState(() {
        _selectedShop = visible.first;
        _collapsed = false;
      });
      if (_carouselController.hasClients) {
        _carouselController.jumpToPage(0);
      }
    }
    if (_showList) return;
    if (city != 'All' && visible.isNotEmpty) {
      _cameraAnim?.stop();
      _mapController.fitCamera(CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(visible.map((s) => s.point).toList()),
        padding: const EdgeInsets.fromLTRB(44, 168, 44, 206),
        maxZoom: 15,
      ));
    } else if (center != null) {
      _animateMapTo(LatLng(center.lat, center.lng), center.zoom);
    }
  }

  void _selectShop(GoldShop shop,
      {bool animateMap = true, bool syncCarousel = true}) {
    final shops = _filteredShops;
    final idx = shops.indexWhere((s) => s.id == shop.id);
    setState(() {
      _selectedShop = shop;
      _collapsed = false;
    });
    if (animateMap && !_showList) {
      _animateMapTo(shop.point, math.max(_currentZoom, 14.8));
    }
    if (syncCarousel && idx >= 0 && _carouselController.hasClients) {
      // Avoid steering the camera through every intermediate store.
      _carouselController.jumpToPage(idx);
    }
  }

  Future<void> _buildRouteToShop(GoldShop shop, {TravelMode? mode}) async {
    final chosenMode = mode ?? _travelMode;
    setState(() {
      _loadingRoute = true;
      _travelMode = chosenMode;
      _routeTargetShop = shop;
      _selectedShop = shop;
      _showList = false;
    });

    // Try acquiring GPS if we don't have it yet so route starts from user.
    var origin = _userGps?.point;
    if (origin == null) {
      final gps = await ShopService.instance
          .getCurrentLocation(requestPermission: true);
      if (gps != null && mounted) {
        setState(() => _userGps = gps);
        origin = gps.point;
      }
    }
    origin ??= _cameraCenter;

    final route = await ShopService.instance.fetchRoute(
      from: origin,
      to: shop.point,
      mode: chosenMode,
    );
    if (!mounted) return;
    setState(() {
      _activeRoute = route;
      _routeFromPoint = origin;
      _routeFromText = _userGps != null &&
              GoldShop.haversineMeters(
                    origin!.latitude,
                    origin.longitude,
                    _userGps!.latitude,
                    _userGps!.longitude,
                  ) <
                  25
          ? 'Your location'
          : 'Selected location';
      _routeToText = shop.name;
      _loadingRoute = false;
    });

    if (route.points.length >= 2) {
      try {
        final bounds = LatLngBounds.fromPoints(route.points);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.fromLTRB(48, 170, 48, 220),
            maxZoom: 16.0,
          ),
        );
      } catch (_) {}
    }
  }

  Future<void> _openDirectionsScreen({
    GoldShop? targetShop,
    LatLng? fromPoint,
    String? fromText,
  }) async {
    var gps = _userGps;
    if (gps == null && fromPoint == null) {
      gps = await ShopService.instance
          .getCurrentLocation(requestPermission: true);
      if (!mounted) return;
      if (gps != null) {
        setState(() => _userGps = gps);
      }
    }

    final originPt = fromPoint ?? gps?.point;
    final originTxt = fromText ??
        (originPt != null
            ? (fromPoint != null ? 'Selected Point' : 'Your location')
            : null);

    final result = await Navigator.push<DirectionsResult>(
      context,
      MaterialPageRoute(
        builder: (_) => DirectionsScreen(
          initialFrom: originPt,
          initialFromText: originTxt,
          initialTo: targetShop?.point ?? _activeRoute?.points.last,
          initialToText: targetShop?.name ?? _routeToText,
          userGps: gps,
          allShops: _allShops,
        ),
      ),
    );

    if (result == null || !mounted) return;

    if (result.startNav) {
      setState(() {
        _routeFromPoint = result.fromLocation;
        _routeFromText = result.fromText;
        _routeToText = result.toText;
      });
      _startLiveNavigation(
        route: result.route,
        mode: result.mode,
        toText: result.toText,
        destinationPoint: result.toLocation,
      );
    } else {
      setState(() {
        _activeRoute = result.route;
        _travelMode = result.mode;
        _routeTargetShop = targetShop;
        _routeFromPoint = result.fromLocation;
        _routeFromText = result.fromText;
        _routeToText = result.toText;
      });
      if (result.route.points.length >= 2) {
        try {
          final bounds = LatLngBounds.fromPoints(result.route.points);
          _mapController.fitCamera(
            CameraFit.bounds(
              bounds: bounds,
              padding: const EdgeInsets.fromLTRB(48, 170, 48, 220),
              maxZoom: 16.0,
            ),
          );
        } catch (_) {}
      }
    }
  }

  void _startLiveNavigation({
    required ShopRouteResult route,
    required TravelMode mode,
    required String toText,
    required LatLng destinationPoint,
  }) {
    _positions?.cancel();
    final journey = ++_journey;
    _cameraAnim?.stop();
    _searchFocus.unfocus();
    setState(() {
      _isNavigating = true;
      _navRoute = _activeRoute = route;
      _progress = NavigationProgress(route);
      _navStatus = AppStrings.of(context).locatingMsg;
      _rerouting = false;
      _lastRetry = null;
      _navTravelMode = mode;
      _navToText = toText;
      _navDestinationPoint = destinationPoint;
      _currentNavStepIndex = 0;
      _userPannedAwayFromNav = false;
      _showList = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || journey != _journey) return;
      _mapController.moveAndRotate(
          _userGps?.point ?? route.points.first, 17, 0);
      _watchJourney(journey);
    });
  }

  Future<void> _watchJourney(int journey) async {
    void unavailable() {
      if (!mounted || journey != _journey) return;
      _stopLiveNavigation();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.of(context).locationUnavailableMsg)),
      );
    }

    try {
      if (!await Geolocator.isLocationServiceEnabled()) return unavailable();
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return unavailable();
      }
      if (!mounted || journey != _journey) return;
      _positions = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 3,
        ),
      ).listen((position) {
        if (!mounted || journey != _journey) return;
        if (position.accuracy > 50 ||
            DateTime.now().difference(position.timestamp).inSeconds > 20) {
          setState(() => _navStatus = AppStrings.of(context).locatingMsg);
          return;
        }
        final gpsHeading = (position.heading.isFinite &&
                position.heading >= 0 &&
                position.heading <= 360 &&
                (position.heading > 0 || position.speed >= 0.5))
            ? position.heading
            : null;
        final gps = UserGpsLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracyMeters: position.accuracy,
          heading: gpsHeading,
        );
        setState(() {
          _userGps = gps;
          if (gpsHeading != null) _userHeading = gpsHeading;
        });
        if (!_userPannedAwayFromNav) _animateMapTo(gps.point, 17);
        _advanceJourney(journey, gps);
      }, onError: (Object _) => unavailable(), onDone: unavailable);
    } catch (_) {
      unavailable();
    }
  }

  Future<void> _advanceJourney(int journey, UserGpsLocation gps) async {
    final dest = _navDestinationPoint!;
    final distance = GoldShop.haversineMeters(
      gps.latitude,
      gps.longitude,
      dest.latitude,
      dest.longitude,
    );
    if (distance <= 25 && gps.accuracyMeters <= 25) {
      _showArrivalDialog();
      _stopLiveNavigation();
      return;
    }
    if (_rerouting) return;
    final progress = _progress!;
    if (!progress.route.isEstimate &&
        progress.route.steps.isNotEmpty &&
        progress.update(gps.point)) {
      setState(() {
        _currentNavStepIndex = progress.step;
        _navStatus = null;
      });
      return;
    }
    final now = DateTime.now();
    if (_lastRetry != null && now.difference(_lastRetry!).inSeconds < 15) {
      setState(() => _navStatus = AppStrings.of(context).noRouteFound);
      return;
    }
    _lastRetry = now;
    _rerouting = true;
    setState(() => _navStatus =
        Localizations.localeOf(context).languageCode == 'ur'
            ? 'راستہ تلاش کیا جا رہا ہے…'
            : 'Finding a route from your location…');
    final route = await ShopService.instance.fetchRoute(
      from: gps.point,
      to: dest,
      mode: _navTravelMode,
    );
    if (!mounted || journey != _journey) return;
    _rerouting = false;
    final updated = NavigationProgress(route);
    if (route.isEstimate ||
        route.steps.isEmpty ||
        !updated.update(_userGps!.point)) {
      setState(() => _navStatus = AppStrings.of(context).noRouteFound);
      return;
    }
    setState(() {
      _progress = updated;
      _navRoute = _activeRoute = route;
      _currentNavStepIndex = updated.step;
      _navStatus = null;
    });
  }

  void _stopLiveNavigation() {
    _journey++;
    _positions?.cancel();
    _positions = null;
    setState(() {
      _activeRoute = null;
      _routeTargetShop = null;
      _routeFromPoint = null;
      _routeFromText = null;
      _routeToText = null;
      _progress = null;
      _isNavigating = false;
      _navRoute = null;
      _userPannedAwayFromNav = false;
    });
  }

  void _showArrivalDialog() {
    final s = AppStrings.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.stars_rounded, color: AppColors.gold, size: 48),
        title: Text(s.arrivedTitle),
        content: Text(
          _navToText.isNotEmpty
              ? 'You have reached $_navToText!'
              : 'You have arrived at your destination!',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(backgroundColor: AppColors.maroon),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _scanCurrentAreaSilent() async {
    if (_scanningArea) return;
    setState(() => _scanningArea = true);
    final found = await ShopService.instance.discoverNearbyOsmShops(
      _cameraCenter,
      radiusMeters: _currentZoom >= 14 ? 2500 : 4500,
      existing: _allShops,
    );
    if (!mounted) return;
    setState(() {
      _scanningArea = false;
      _showScanAreaPill = false;
      if (found.isNotEmpty) {
        _allShops = [..._allShops, ...found];
      }
    });
  }

  Future<void> _scanCurrentArea() async {
    if (_scanningArea) return;
    final s = AppStrings.of(context);
    setState(() => _scanningArea = true);
    final found = await ShopService.instance.discoverNearbyOsmShops(
      _cameraCenter,
      radiusMeters: _currentZoom >= 14 ? 2500 : 4500,
      existing: _allShops,
    );
    if (!mounted) return;
    setState(() {
      _scanningArea = false;
      _showScanAreaPill = false;
      if (found.isNotEmpty) {
        _allShops = [..._allShops, ...found];
        _selectedCity = 'All';
        _selectedShop = found.first;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.discoveredShopsMsg(found.length))),
    );
  }

  Future<void> _openShopDetails(GoldShop shop) async {
    final result = await Navigator.push<DirectionsResult>(
      context,
      MaterialPageRoute<DirectionsResult>(
        builder: (_) => ShopDetailScreen(
          shop: shop,
          userLocation: _userGps?.point,
        ),
      ),
    );
    if (!mounted) return;
    if (result != null && result.startNav) {
      _startLiveNavigation(
        route: result.route,
        mode: result.mode,
        toText: result.toText,
        destinationPoint: result.toLocation,
      );
    }
    _loadShops();
  }

  Future<void> _startAddShop() async {
    final s = AppStrings.of(context);
    if (!PocketBaseService.instance.signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.signInToAddShop)),
      );
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
      );
      if (!mounted || !PocketBaseService.instance.signedIn) return;
    }

    setState(() {
      _showList = false;
      _pickingLocation = true;
      _activeRoute = null;
      _routeTargetShop = null;
      _routeFromPoint = null;
      _routeFromText = null;
      _routeToText = null;
    });
    if (_currentZoom < 14) {
      final target = _userGps?.point ?? _cameraCenter;
      _animateMapTo(target, 15.5);
    }
    _triggerReverseGeocode(_cameraCenter);
  }

  void _triggerReverseGeocode(LatLng center) {
    _reverseGeocodeDebounce?.cancel();
    setState(() => _reverseGeocoding = true);
    _reverseGeocodeDebounce =
        Timer(const Duration(milliseconds: 450), () async {
      final res = await ShopService.instance
          .reverseGeocode(center.latitude, center.longitude);
      if (!mounted || !_pickingLocation) return;
      setState(() {
        _detectedAddress = res.address;
        _detectedCity = res.city;
        _reverseGeocoding = false;
      });
    });
  }

  Future<void> _confirmPinnedLocation() async {
    final point = _cameraCenter;
    final s = AppStrings.of(context);
    final nameCtrl = TextEditingController();
    final addressCtrl = TextEditingController(text: _detectedAddress);
    final phoneCtrl = TextEditingController();
    final cities =
        ShopService.cityCenters.keys.where((c) => c != 'All').toList();
    String selectedCity =
        cities.contains(_detectedCity) ? _detectedCity : cities.first;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(s.addShopTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: s.shopName),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedCity,
                  decoration: InputDecoration(labelText: s.cityLabel),
                  items: [
                    for (final c in cities)
                      DropdownMenuItem(value: c, child: Text(c))
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedCity = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addressCtrl,
                  decoration: InputDecoration(labelText: s.addressLabel),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: s.phoneOptionalLabel),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: Text(s.addShopButton),
            ),
          ],
        ),
      ),
    );

    final name = nameCtrl.text.trim();
    final address = addressCtrl.text.trim();
    final phone = phoneCtrl.text.trim();
    nameCtrl.dispose();
    addressCtrl.dispose();
    phoneCtrl.dispose();

    if (saved != true || name.isEmpty) return;

    setState(() => _pickingLocation = false);

    try {
      final created = await ShopService.instance.addShop(
        name: name,
        city: selectedCity,
        address: address,
        latitude: point.latitude,
        longitude: point.longitude,
        phone: phone,
      );
      if (!mounted) return;
      setState(() {
        _allShops.add(created);
        _selectedShop = created;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.shopAddedMsg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(formatPocketBaseError(e, s))),
      );
    }
  }

  void _openLayerPickerSheet(MapLayerStyle current) {
    final s = AppStrings.of(context);
    final options = [
      (
        style: MapLayerStyle.googleLike,
        label: s.isUrdu ? 'سڑکیں' : 'Streets',
        icon: Icons.map_rounded,
      ),
      (
        style: MapLayerStyle.modern,
        label: s.layerModern,
        icon: Icons.terrain_rounded,
      ),
      (
        style: MapLayerStyle.standard,
        label: s.layerStandard,
        icon: Icons.streetview_rounded,
      ),
      (
        style: MapLayerStyle.satellite,
        label: s.layerSatellite,
        icon: Icons.satellite_alt_rounded,
      ),
      (
        style: MapLayerStyle.dark,
        label: s.layerDark,
        icon: Icons.nights_stay_rounded,
      ),
    ];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.mapLayersTooltip,
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final opt in options)
                      ChoiceChip(
                        showCheckmark: false,
                        avatar: Icon(opt.icon, size: 19),
                        label: Text(opt.label),
                        selected: current == opt.style,
                        backgroundColor: scheme.surfaceContainerHigh,
                        selectedColor: scheme.primaryContainer,
                        onSelected: (_) {
                          setState(() => _layerOverride = opt.style);
                          Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildClusterBadge(MapClusterNode cluster) {
    final size = cluster.count >= 100
        ? 48.0
        : cluster.count >= 20
            ? 42.0
            : 36.0;
    return GestureDetector(
      onTap: () {
        final targetZoom = math.min(16.0, _currentZoom + 2.5);
        _animateMapTo(cluster.center, targetZoom);
      },
      child: Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.brandGradient,
            border: Border.all(color: Colors.white, width: 2.4),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            '${cluster.count}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  double _bearingDegrees(LatLng from, LatLng to) {
    final lat1 = from.latitude * math.pi / 180.0;
    final lat2 = to.latitude * math.pi / 180.0;
    final dLon = (to.longitude - from.longitude) * math.pi / 180.0;
    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    return (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
  }

  /// Returns the direction (degrees clockwise from north) the user arrow
  /// should point: live GPS heading first, otherwise bearing along the active
  /// route segment / next step so the arrow immediately points where you're
  /// heading when starting navigation or viewing directions.
  double? _effectiveUserHeading() {
    final gps = _userGps;
    if (gps == null) return null;
    if (_userHeading != null) return _userHeading;
    if (gps.heading != null) return gps.heading;

    final route = _isNavigating ? _navRoute : _activeRoute;
    if (route != null && route.points.length >= 2) {
      if (_isNavigating && _currentNavStepIndex + 1 < route.steps.length) {
        final nextLoc = route.steps[_currentNavStepIndex + 1].location;
        if (GoldShop.haversineMeters(
              gps.latitude,
              gps.longitude,
              nextLoc.latitude,
              nextLoc.longitude,
            ) >
            3) {
          return _bearingDegrees(gps.point, nextLoc);
        }
      }
      for (final pt in route.points.skip(1)) {
        if (GoldShop.haversineMeters(
              gps.latitude,
              gps.longitude,
              pt.latitude,
              pt.longitude,
            ) >
            8) {
          return _bearingDegrees(gps.point, pt);
        }
      }
    }

    if (_isNavigating && _navDestinationPoint != null) {
      return _bearingDegrees(gps.point, _navDestinationPoint!);
    }
    return null;
  }

  Widget _buildUserLocationMarker() {
    final heading = _effectiveUserHeading();
    if (heading == null && !_isNavigating) {
      return Center(
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1A73E8),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [
              BoxShadow(color: Colors.black38, blurRadius: 6),
            ],
          ),
        ),
      );
    }

    final angleRad = (heading ?? 0) * math.pi / 180.0;
    return Transform.rotate(
      angle: angleRad,
      child: CustomPaint(
        size: const Size(68, 68),
        painter: _NavigationArrowPainter(isNavigating: _isNavigating),
      ),
    );
  }

  Widget _buildShopMarker(GoldShop shop, {required bool isSelected}) {
    final saved = _saved.contains(shop);
    final colors = Theme.of(context).colorScheme;
    if (!isSelected && _currentZoom < 16 && !shop.hasRatings) {
      return Semantics(
        label: shop.name,
        button: true,
        child: GestureDetector(
          onTap: () => _selectShop(shop),
          child: Center(
              child: Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: saved ? AppColors.goldLight : colors.surfaceContainerLow,
              border: Border.all(
                  color: saved ? AppColors.goldDark : colors.primary,
                  width: 1.6),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black26, blurRadius: 5, offset: Offset(0, 2))
              ],
            ),
            child: Icon(saved ? Icons.bookmark_rounded : Icons.diamond_outlined,
                color: saved ? AppColors.maroon : colors.primary, size: 18),
          )),
        ),
      );
    }
    final bgColor = isSelected ? AppColors.maroon : AppColors.maroonDark;
    final borderColor = isSelected ? Colors.white : AppColors.goldLight;
    final shortLabel = shop.name;

    return GestureDetector(
      onTap: () => _selectShop(shop),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: EdgeInsets.symmetric(
              horizontal: isSelected ? 9 : 7,
              vertical: isSelected ? 5 : 3,
            ),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: borderColor,
                width: isSelected ? 2.0 : 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color:
                      Colors.black.withValues(alpha: isSelected ? 0.38 : 0.25),
                  blurRadius: isSelected ? 10 : 5,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  shop.hasRatings ? Icons.star_rounded : Icons.diamond_outlined,
                  color: isSelected ? Colors.white : AppColors.goldLight,
                  size: isSelected ? 14 : 12,
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    isSelected
                        ? (shop.hasRatings
                            ? '$shortLabel · ${shop.averageRating.toStringAsFixed(1)}'
                            : shortLabel)
                        : (shop.hasRatings
                            ? shop.averageRating.toStringAsFixed(1)
                            : shortLabel),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isSelected ? 11.5 : 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          CustomPaint(
            size: const Size(10, 6),
            painter: _PinPointerPainter(bgColor),
          ),
        ],
      ),
    );
  }

  Widget _mapControlBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
    Widget? customChild,
    bool highlighted = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: highlighted ? scheme.primaryContainer : scheme.surface,
        elevation: 3,
        shadowColor: Colors.black38,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: customChild ??
                  Icon(
                    icon,
                    size: 20,
                    color: highlighted ? scheme.primary : scheme.onSurface,
                  ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomCarousel(List<GoldShop> shops, AppStrings s) {
    final ref = _radiusCenter ?? _referenceOrigin;

    return PageView.builder(
      controller: _carouselController,
      itemCount: shops.length,
      onPageChanged: (idx) {
        final shop = shops[idx];
        setState(() => _selectedShop = shop);
        _animateMapTo(shop.point, math.max(_currentZoom, 14.5));
      },
      itemBuilder: (context, idx) {
        final shop = shops[idx];
        final dist = GoldShop.formatDistance(
          shop.distanceMetersFrom(ref.latitude, ref.longitude),
        );
        return ShopPreview(
          key: ValueKey(shop.id),
          shop: shop,
          distance: dist,
          bookmark: _bookmark(shop),
          onRoute: () => _buildRouteToShop(shop),
          onDirections: () => _openDirectionsScreen(targetShop: shop),
          onDetails: () => _openShopDetails(shop),
          onCall: () => ShopService.instance.callPhone(shop.primaryPhone),
          onCollapse: () => setState(() => _collapsed = true),
        );
      },
    );
  }

  Widget _buildManeuverIcon(RouteStep step, {double size = 20, Color? color}) {
    final iconData = switch (step.modifier) {
      'left' => Icons.turn_left_rounded,
      'right' => Icons.turn_right_rounded,
      'slight left' => Icons.turn_slight_left_rounded,
      'slight right' => Icons.turn_slight_right_rounded,
      'sharp left' => Icons.turn_sharp_left_rounded,
      'sharp right' => Icons.turn_sharp_right_rounded,
      'uturn' => Icons.u_turn_left_rounded,
      _ => step.isArrive
          ? Icons.location_on_rounded
          : (step.isDepart
              ? Icons.my_location_rounded
              : Icons.straight_rounded),
    };
    return Icon(iconData, size: size, color: color ?? AppColors.maroon);
  }

  Widget _buildLiveNavHeader(AppStrings s, ThemeData theme, bool isUrdu) {
    if (_navStatus != null) {
      return Material(
        color: const Color(0xFF1B5E20),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_navStatus!,
              style: const TextStyle(color: Colors.white, fontSize: 17)),
        ),
      );
    }
    if (_navRoute == null || _navRoute!.steps.isEmpty) {
      return const SizedBox.shrink();
    }

    final step = _currentNavStepIndex < _navRoute!.steps.length
        ? _navRoute!.steps[_currentNavStepIndex]
        : _navRoute!.steps.last;

    final nextStep = _currentNavStepIndex + 1 < _navRoute!.steps.length
        ? _navRoute!.steps[_currentNavStepIndex + 1]
        : null;

    final distStr = GoldShop.formatDistance(_progress!.toTurn);

    return Material(
      elevation: 6,
      color: const Color(0xFF1B5E20),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(50),
                    shape: BoxShape.circle,
                  ),
                  child:
                      _buildManeuverIcon(step, size: 28, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        distStr.isNotEmpty ? 'In $distStr' : '',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        step.instruction(urdu: isUrdu),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (nextStep != null) ...[
              const Divider(color: Colors.white24, height: 16),
              Row(
                children: [
                  const Text(
                    'Then: ',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _buildManeuverIcon(nextStep, size: 16, color: Colors.white70),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      nextStep.instruction(urdu: isUrdu),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLiveNavBottomCard(AppStrings s, ThemeData theme) {
    if (_navRoute == null) return const SizedBox.shrink();

    final remaining = _progress!.summary;
    final modeIcon = switch (_navTravelMode) {
      TravelMode.driving => Icons.directions_car_rounded,
      TravelMode.cycling => Icons.two_wheeler_rounded,
      TravelMode.walking => Icons.directions_walk_rounded,
    };

    return Material(
      elevation: 8,
      color: theme.colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.maroon.withAlpha(30),
                radius: 22,
                child: Icon(modeIcon, color: AppColors.maroon, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_navStatus == null)
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            remaining.formattedDuration,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1B5E20),
                            ),
                          ),
                          Text('(${remaining.formattedDistance})'),
                        ],
                      ),
                    const SizedBox(height: 2),
                    Text(
                      _navStatus != null
                          ? _navToText
                          : '${s.arriveAtLabel(remaining.arrivalTime())}'
                              '${_navToText.isNotEmpty ? " · $_navToText" : ""}',
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.textTheme.bodySmall?.color,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_userPannedAwayFromNav)
                IconButton(
                  tooltip: s.recenterButton,
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: Colors.blueAccent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.my_location_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  onPressed: () {
                    setState(() => _userPannedAwayFromNav = false);
                    final userPt = _userGps?.point ?? _navRoute!.points.first;
                    _animateMapTo(userPt, 17.0);
                  },
                ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: s.exitNavTooltip,
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                onPressed: _stopLiveNavigation,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveRouteBanner(AppStrings s) {
    final route = _activeRoute;
    final target = _routeTargetShop;
    final destinationName = target?.name ?? _routeToText;
    if ((route == null && !_loadingRoute) || destinationName == null) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final hasCustomOrigin = _routeFromPoint != null &&
        (_userGps == null ||
            GoldShop.haversineMeters(
                  _routeFromPoint!.latitude,
                  _routeFromPoint!.longitude,
                  _userGps!.latitude,
                  _userGps!.longitude,
                ) >=
                25);
    final routeLabel = hasCustomOrigin && (_routeFromText?.isNotEmpty ?? false)
        ? '${_routeFromText!} → $destinationName'
        : destinationName;
    final destPoint = target?.point ?? route?.points.last;

    return Material(
      color: scheme.surface,
      elevation: 5,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _openDirectionsScreen(
                  targetShop: target,
                  fromPoint: _routeFromPoint,
                  fromText: _routeFromText,
                ),
                child: Row(
                  children: [
                    Icon(
                      switch (_travelMode) {
                        TravelMode.driving => Icons.directions_car_rounded,
                        TravelMode.cycling => Icons.two_wheeler_rounded,
                        TravelMode.walking => Icons.directions_walk_rounded,
                      },
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _loadingRoute
                          ? Text(
                              '$destinationName...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${route!.formattedDuration} (${route.formattedDistance})',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(color: scheme.primary),
                                ),
                                Text(
                                  routeLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            ElevatedButton.icon(
              onPressed: route != null && destPoint != null
                  ? () => _startLiveNavigation(
                        route: route,
                        mode: _travelMode,
                        toText: destinationName,
                        destinationPoint: destPoint,
                      )
                  : null,
              icon: const Icon(Icons.navigation_rounded, size: 16),
              label: Text(s.startNavButton),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.maroon,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: s.clearRouteTooltip,
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() {
                _activeRoute = null;
                _routeTargetShop = null;
                _routeFromPoint = null;
                _routeFromText = null;
                _routeToText = null;
              }),
              icon: const Icon(Icons.close, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListView(List<GoldShop> shops, AppStrings s) {
    final ref = _radiusCenter ?? _referenceOrigin;

    if (shops.isEmpty) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(s.noShopsFound),
        TextButton(onPressed: _resetFilters, child: Text(s.clearFilters)),
      ]));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 130, 12, 92),
      itemCount: shops.length,
      itemBuilder: (context, idx) {
        final shop = shops[idx];
        final dist = GoldShop.formatDistance(
          shop.distanceMetersFrom(ref.latitude, ref.longitude),
        );
        return Card(
          child: ListTile(
            leading: _bookmark(shop),
            title: Text(shop.name),
            subtitle: Text(
              '${shop.city} · ${s.awaySuffix(dist)}'
              '${shop.address.isNotEmpty ? "\n${shop.address}" : ""}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            isThreeLine: shop.address.isNotEmpty,
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: AppColors.gold,
                      size: 16,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      shop.hasRatings
                          ? shop.averageRating.toStringAsFixed(1)
                          : s.newShopTag,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Text(
                  '(${shop.reviewCount})',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            onTap: () => _openShopDetails(shop),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';
    final scheme = theme.colorScheme;
    final shops = _filteredShops;
    final activeStyle = _layerOverride ?? defaultMapStyle(theme.brightness);
    final previewHeight = 166.0 +
        74 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0.0, 2.0);
    final bottomSpace = _isNavigating
        ? 108.0
        : _pickingLocation
            ? 170.0
            : shops.isEmpty
                ? 20.0
                : _collapsed
                    ? 66.0
                    : previewHeight + 16;
    final compact = MediaQuery.sizeOf(context).height - bottomSpace < 445;
    final filtered = _selectedCity != 'All' ||
        _radiusKm != 0 ||
        _savedOnly ||
        _onlyFourPlus ||
        _onlyWithPhone ||
        _search.text.isNotEmpty;
    final clusters = MapClusterer.cluster(
      _showList || _isNavigating ? const <GoldShop>[] : shops,
      _currentZoom,
      selectedShopId: _currentZoom >= 10 ? _selectedShop?.id : null,
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // 1. Full-bleed Map or List
          if (_showList)
            _buildListView(shops, s)
          else
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _cameraCenter,
                initialZoom: _currentZoom,
                minZoom: 4.5,
                maxZoom: 19.0,
                onPositionChanged: (camera, hasGesture) {
                  final zoomChanged =
                      (camera.zoom - _lastClusterZoom).abs() >= 0.35 ||
                          camera.zoom.floor() != _lastClusterZoom.floor();
                  if (zoomChanged) _lastClusterZoom = camera.zoom;
                  final rotChanged =
                      (camera.rotation - _cameraRotation).abs() >= 1.0;
                  _cameraCenter = camera.center;
                  _currentZoom = camera.zoom;
                  _cameraRotation = camera.rotation;

                  if (hasGesture && _isNavigating) {
                    _cameraAnim?.stop();
                    if (!_userPannedAwayFromNav) {
                      setState(() => _userPannedAwayFromNav = true);
                    }
                  }

                  if (_pickingLocation && hasGesture) {
                    _triggerReverseGeocode(camera.center);
                  } else if (hasGesture &&
                      camera.zoom >= 11.5 &&
                      !_showScanAreaPill &&
                      !_isNavigating) {
                    setState(() => _showScanAreaPill = true);
                    if (_autoScanOnPan) {
                      _autoScanDebounceTimer?.cancel();
                      _autoScanDebounceTimer =
                          Timer(const Duration(milliseconds: 800), () {
                        if (mounted &&
                            !_scanningArea &&
                            !_pickingLocation &&
                            !_isNavigating) {
                          _scanCurrentAreaSilent();
                        }
                      });
                    }
                  } else if (zoomChanged || rotChanged) {
                    if (mounted) setState(() {});
                  }
                },
                onTap: (_, __) {
                  if (_searchFocus.hasFocus) _searchFocus.unfocus();
                  if (_placeSuggestions.isNotEmpty) {
                    setState(() => _placeSuggestions = const []);
                  }
                },
              ),
              children: [
                ...buildBaseTileLayers(activeStyle),

                if (_radiusCenter != null &&
                    !_pickingLocation &&
                    !_isNavigating)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: _radiusCenter!,
                        radius: _radiusKm * 1000.0,
                        useRadiusInMeter: true,
                        color: scheme.primary.withValues(alpha: 0.06),
                        borderColor: scheme.primary.withValues(alpha: 0.6),
                        borderStrokeWidth: 2,
                      ),
                    ],
                  ),

                // GPS Accuracy Halo (in real meters!)
                if (_userGps != null)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: _userGps!.point,
                        radius: math.max(25.0, _userGps!.accuracyMeters),
                        useRadiusInMeter: true,
                        color: const Color(0xFF1A73E8).withValues(alpha: 0.16),
                        borderColor:
                            const Color(0xFF1A73E8).withValues(alpha: 0.45),
                        borderStrokeWidth: 1.5,
                      ),
                    ],
                  ),

                // Active Road Route Polyline
                if (_activeRoute != null && _activeRoute!.points.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _activeRoute!.points,
                        strokeWidth: 5.5,
                        color: const Color(0xFF1A73E8),
                        borderStrokeWidth: 2.2,
                        borderColor: Colors.white,
                        pattern: _activeRoute!.isEstimate
                            ? StrokePattern.dashed(segments: const [10, 8])
                            : const StrokePattern.solid(),
                      ),
                    ],
                  ),

                // Clustered Shop Markers + User Blue Dot
                MarkerLayer(
                  rotate: true,
                  markers: [
                    if (_activeRoute != null &&
                        _routeFromPoint != null &&
                        (_userGps == null ||
                            GoldShop.haversineMeters(
                                  _routeFromPoint!.latitude,
                                  _routeFromPoint!.longitude,
                                  _userGps!.latitude,
                                  _userGps!.longitude,
                                ) >=
                                25))
                      Marker(
                        point: _routeFromPoint!,
                        width: 34,
                        height: 34,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.green.shade700,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black38,
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.trip_origin_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    if (_userGps != null)
                      Marker(
                        point: _userGps!.point,
                        rotate: false,
                        width: 68,
                        height: 68,
                        child: _buildUserLocationMarker(),
                      ),
                    if (_isNavigating)
                      Marker(
                        point: _navDestinationPoint!,
                        child: const Icon(Icons.location_on,
                            color: Colors.red, size: 32),
                      )
                    else
                      for (final node in clusters)
                        if (node.isCluster)
                          Marker(
                            point: node.center,
                            width: 52,
                            height: 52,
                            child: _buildClusterBadge(node),
                          )
                        else
                          Marker(
                            point: node.singleShop.point,
                            width: _currentZoom >= 10 &&
                                    _selectedShop?.id == node.singleShop.id
                                ? 168
                                : (_currentZoom >= 14.5 ? 124 : 68),
                            height: _currentZoom >= 10 &&
                                    _selectedShop?.id == node.singleShop.id
                                ? 44
                                : 38,
                            alignment: Alignment.topCenter,
                            child: _buildShopMarker(
                              node.singleShop,
                              isSelected: _currentZoom >= 10 &&
                                  _selectedShop?.id == node.singleShop.id,
                            ),
                          ),
                  ],
                ),

                // Attribution pill
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: 8,
                      bottom:
                          bottomSpace + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.52),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: GestureDetector(
                          onTap: _showShopSources,
                          child: Text(
                            '${mapAttribution(activeStyle)} · Overture Maps',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

          // 2. Precision Crosshair Overlay when adding a shop
          if (_pickingLocation && !_showList)
            IgnorePointer(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 34),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.maroon,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 6),
                          ],
                        ),
                        child: Text(
                          s.addShopTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.location_on_rounded,
                        size: 44,
                        color: AppColors.goldDark,
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 3. Top Floating Google-Maps Search Pill / Live Nav Header + Filters + Place Suggestions
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: _isNavigating
                  ? _buildLiveNavHeader(s, theme, isUrdu)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Material(
                          color: scheme.surface,
                          elevation: 5,
                          shadowColor: Colors.black38,
                          borderRadius: BorderRadius.circular(28),
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.maybePop(context),
                                icon: const Icon(Icons.arrow_back),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _search,
                                  focusNode: _searchFocus,
                                  onChanged: _onSearchChanged,
                                  decoration: InputDecoration(
                                    hintText: s.searchShopsHint,
                                    filled: false,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 12,
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                  ),
                                ),
                              ),
                              if (_search.text.isNotEmpty)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    _search.clear();
                                    setState(
                                        () => _placeSuggestions = const []);
                                  },
                                  icon: const Icon(Icons.clear, size: 19),
                                ),
                              IconButton(
                                tooltip: _showList
                                    ? s.mapViewLabel
                                    : s.listViewLabel,
                                onPressed: () =>
                                    setState(() => _showList = !_showList),
                                icon: Icon(
                                  _showList
                                      ? Icons.map_outlined
                                      : Icons.format_list_bulleted_rounded,
                                ),
                              ),
                              if (_loading)
                                const Padding(
                                    padding: EdgeInsets.all(14),
                                    child: SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2)))
                              else
                                PopupMenuButton<String>(
                                  onSelected: (item) {
                                    switch (item) {
                                      case 'refresh':
                                        _loadShops();
                                      case 'clear':
                                        _resetFilters();
                                      case 'directions':
                                        _openDirectionsScreen(
                                            targetShop:
                                                shops.contains(_selectedShop)
                                                    ? _selectedShop
                                                    : null);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                        value: 'directions',
                                        child: Text(s.directionsButton)),
                                    if (filtered)
                                      PopupMenuItem(
                                          value: 'clear',
                                          child: Text(s.clearFilters)),
                                    PopupMenuItem(
                                        value: 'refresh',
                                        child: Text(s.refresh)),
                                  ],
                                ),
                            ],
                          ),
                        ),

                        // Nominatim Place Autocomplete Dropdown
                        if (_placeSuggestions.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Material(
                              color: scheme.surface,
                              elevation: 6,
                              borderRadius: BorderRadius.circular(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(14, 8, 14, 2),
                                    child: Text(
                                      s.placesInPakistanHeading,
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: scheme.primary,
                                      ),
                                    ),
                                  ),
                                  for (final p in _placeSuggestions.take(3))
                                    ListTile(
                                      dense: true,
                                      leading: const Icon(
                                        Icons.place_outlined,
                                        size: 20,
                                      ),
                                      title: Text(
                                        p.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        p.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onTap: () => _jumpToPlace(p),
                                    ),
                                ],
                              ),
                            ),
                          ),

                        // Sort, Filter & City Quick-Jump Chips
                        if (_placeSuggestions.isEmpty && !_pickingLocation) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 36,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(end: 6),
                                  child: ActionChip(
                                    backgroundColor: scheme.primaryContainer,
                                    avatar: const Icon(Icons.location_city,
                                        size: 16),
                                    label: Text(_selectedCity == 'All'
                                        ? s.cityLabel
                                        : _selectedCity),
                                    onPressed: _pickCity,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: FilterChip(
                                    backgroundColor: scheme.surface,
                                    elevation: 2,
                                    avatar: Icon(
                                      _sortMode == ShopSortMode.nearest
                                          ? Icons.near_me_outlined
                                          : Icons.workspace_premium_outlined,
                                      size: 15,
                                    ),
                                    label: Text(
                                      _sortMode == ShopSortMode.nearest
                                          ? s.sortNearest
                                          : s.sortTopRated,
                                    ),
                                    selected: true,
                                    onSelected: (_) => setState(() {
                                      _sortMode =
                                          _sortMode == ShopSortMode.nearest
                                              ? ShopSortMode.topRated
                                              : ShopSortMode.nearest;
                                    }),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: FilterChip(
                                    backgroundColor: scheme.surface,
                                    elevation: 2,
                                    label: Text(s.filterFourPlus),
                                    selected: _onlyFourPlus,
                                    onSelected: (v) =>
                                        setState(() => _onlyFourPlus = v),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: FilterChip(
                                    backgroundColor: scheme.surface,
                                    elevation: 2,
                                    label: Text(s.filterHasPhone),
                                    selected: _onlyWithPhone,
                                    onSelected: (v) =>
                                        setState(() => _onlyWithPhone = v),
                                  ),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(end: 6),
                                  child: FilterChip(
                                    backgroundColor: scheme.surface,
                                    elevation: 2,
                                    avatar: const Icon(Icons.bookmark_border,
                                        size: 16),
                                    label: Text(
                                        "${isUrdu ? 'محفوظ' : 'Saved'} (${_saved.length})"),
                                    selected: _savedOnly,
                                    onSelected: (v) =>
                                        setState(() => _savedOnly = v),
                                  ),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(end: 6),
                                  child: PopupMenuButton<int>(
                                    tooltip:
                                        isUrdu ? 'فاصلہ' : 'Filter by distance',
                                    onSelected: (km) => setState(() {
                                      _radiusKm = km;
                                      _radiusCenter =
                                          km == 0 ? null : _referenceOrigin;
                                    }),
                                    itemBuilder: (_) => [
                                      for (final km in [0, 1, 2, 5, 10, 25])
                                        CheckedPopupMenuItem(
                                          value: km,
                                          checked: km == _radiusKm,
                                          child: Text(km == 0
                                              ? (isUrdu
                                                  ? 'کوئی بھی فاصلہ'
                                                  : 'Any distance')
                                              : _userGps == null
                                                  ? (isUrdu
                                                      ? 'نقشے کے مرکز سے $km کلومیٹر'
                                                      : '$km km from map center')
                                                  : (isUrdu
                                                      ? 'میرے مقام سے $km کلومیٹر'
                                                      : '$km km from me')),
                                        ),
                                    ],
                                    child: Chip(
                                      backgroundColor: _radiusKm == 0
                                          ? scheme.surface
                                          : scheme.secondaryContainer,
                                      elevation: 2,
                                      avatar: const Icon(Icons.radar, size: 16),
                                      label: Text(_radiusKm == 0
                                          ? (isUrdu ? 'فاصلہ' : 'Distance')
                                          : (isUrdu
                                              ? '$_radiusKm کلومیٹر'
                                              : '$_radiusKm km')),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ActionChip(
                                    backgroundColor: scheme.primaryContainer,
                                    avatar: Icon(Icons.directions_rounded,
                                        size: 16,
                                        color: scheme.onPrimaryContainer),
                                    label: Text(
                                      s.directionsButton,
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: scheme.onPrimaryContainer),
                                    ),
                                    onPressed: () => _openDirectionsScreen(
                                      targetShop: shops.contains(_selectedShop)
                                          ? _selectedShop
                                          : null,
                                    ),
                                  ),
                                ),
                                for (final city in ShopService.cityCenters.keys)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      backgroundColor: scheme.surface,
                                      elevation: 2,
                                      label: Text(
                                        city == 'All'
                                            ? '${s.allCitiesLabel} (${shops.length})'
                                            : city,
                                      ),
                                      selected: _selectedCity == city,
                                      onSelected: (_) => _selectCity(city),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],

                        // Active Route Banner
                        if (!_pickingLocation &&
                            (_activeRoute != null || _loadingRoute)) ...[
                          const SizedBox(height: 8),
                          _buildActiveRouteBanner(s),
                        ],

                        // "Search this area" Live Overpass Discovery Pill
                        if (!_showList &&
                            !_pickingLocation &&
                            _activeRoute == null &&
                            (_showScanAreaPill || _scanningArea)) ...[
                          const SizedBox(height: 8),
                          Material(
                            color: scheme.surface,
                            elevation: 4,
                            shadowColor: Colors.black38,
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: _scanningArea ? null : _scanCurrentArea,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_scanningArea)
                                      const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    else
                                      Icon(
                                        Icons.travel_explore_rounded,
                                        size: 16,
                                        color: scheme.primary,
                                      ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _scanningArea
                                          ? s.scanningAreaLabel
                                          : s.scanAreaButton,
                                      style: TextStyle(
                                        color: scheme.primary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],

                        // Offline notice
                        if (!_fromServer && !_loading && !_pickingLocation) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              s.offlineShopsBanner,
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),

          // 4. Right-Edge Floating Map Controls (Compass, Layers, Zoom +/-, GPS, Add Shop)
          if (!_showList && !_isNavigating)
            Positioned(
              right: 12,
              bottom: bottomSpace + MediaQuery.paddingOf(context).bottom + 6,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_cameraRotation.abs() > 1.5) ...[
                    _mapControlBtn(
                      icon: Icons.explore_outlined,
                      tooltip: s.resetNorthTooltip,
                      highlighted: true,
                      onTap: () => _animateMapTo(
                        _cameraCenter,
                        _currentZoom,
                        destRotation: 0.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _mapControlBtn(
                    icon: Icons.layers_outlined,
                    tooltip: s.mapLayersTooltip,
                    highlighted: _layerOverride != null,
                    onTap: () => _openLayerPickerSheet(activeStyle),
                  ),
                  const SizedBox(height: 8),
                  if (!compact) ...[
                    _mapControlBtn(
                      icon: Icons.add,
                      tooltip: 'Zoom in',
                      onTap: () => _animateMapTo(
                        _cameraCenter,
                        math.min(19.0, _currentZoom + 1.2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    _mapControlBtn(
                      icon: Icons.remove,
                      tooltip: 'Zoom out',
                      onTap: () => _animateMapTo(
                        _cameraCenter,
                        math.max(4.5, _currentZoom - 1.2),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _mapControlBtn(
                    icon: _userGps != null
                        ? Icons.my_location_rounded
                        : Icons.location_searching_rounded,
                    tooltip: s.myLocationTooltip,
                    highlighted: _userGps != null,
                    onTap: _locatingGps ? null : _goToMyLocation,
                    customChild: _locatingGps
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                  ),
                  if (!_pickingLocation) ...[
                    const SizedBox(height: 8),
                    _mapControlBtn(
                      icon: Icons.add_business_outlined,
                      tooltip: s.addShopButton,
                      onTap: _startAddShop,
                    ),
                  ],
                ],
              ),
            ),

          // 5. Bottom Precision Pin-Picker Sheet OR Live Navigation Card OR Swipeable Shop Preview Carousel
          if (_isNavigating)
            Align(
              alignment: Alignment.bottomCenter,
              child: _buildLiveNavBottomCard(s, theme),
            )
          else if (_pickingLocation)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Material(
                    color: scheme.surface,
                    elevation: 8,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            s.moveMapToPinPrompt,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.place_outlined, size: 18),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _reverseGeocoding
                                      ? s.detectingAddressLabel
                                      : (_detectedAddress.isNotEmpty
                                          ? '$_detectedAddress ($_detectedCity)'
                                          : '${_cameraCenter.latitude.toStringAsFixed(5)}, ${_cameraCenter.longitude.toStringAsFixed(5)}'),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: () =>
                                    setState(() => _pickingLocation = false),
                                icon: const Icon(Icons.close, size: 18),
                                label: Text(s.cancel),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed:
                                    _locatingGps ? null : _goToMyLocation,
                                icon: const Icon(Icons.my_location, size: 17),
                                label: Text(s.useMyGpsButton),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  onPressed: _confirmPinnedLocation,
                                  child: Text(s.confirmPinLocationButton),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
          else if (!_showList && shops.isNotEmpty)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Stack(alignment: Alignment.bottomCenter, children: [
                    IgnorePointer(
                        ignoring: _collapsed,
                        child: AnimatedSlide(
                          offset:
                              _collapsed ? const Offset(0, 1.2) : Offset.zero,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          child: SizedBox(
                              height: previewHeight,
                              child: _buildBottomCarousel(shops, s)),
                        )),
                    if (_collapsed)
                      FilledButton.icon(
                        onPressed: () => setState(() => _collapsed = false),
                        icon: const Icon(Icons.keyboard_arrow_up),
                        label: Text('${s.showShops} (${shops.length})'),
                      ),
                  ]),
                ),
              ),
            )
          else if (!_showList && !_loading && !_pickingLocation)
            Positioned(
              bottom: 24,
              left: 16,
              right: 80,
              child: SafeArea(
                  top: false,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_savedOnly && _saved.length == 0
                            ? (isUrdu
                                ? 'دکان محفوظ کرنے کے لیے بک مارک دبائیں'
                                : 'Tap a shop’s bookmark to save it here.')
                            : s.noShopsFound),
                        if (filtered)
                          TextButton(
                              onPressed: _resetFilters,
                              child: Text(s.clearFilters)),
                      ]),
                    ),
                  )),
            )
          else if (_showList)
            Positioned(
              right: 16,
              bottom: 16,
              child: SafeArea(
                child: FloatingActionButton.extended(
                  onPressed: _startAddShop,
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: Text(s.addShopButton),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PinPointerPainter extends CustomPainter {
  const _PinPointerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PinPointerPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Google Maps-style directional arrow puck pointing straight up (0° north);
/// rotated by the caller to match live GPS heading or route bearing.
class _NavigationArrowPainter extends CustomPainter {
  const _NavigationArrowPainter({required this.isNavigating});
  final bool isNavigating;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Translucent forward-facing direction cone.
    final coneRect = Rect.fromCircle(center: center, radius: size.width * 0.46);
    final conePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF1A73E8).withValues(alpha: 0.42),
          const Color(0xFF1A73E8).withValues(alpha: 0.0),
        ],
      ).createShader(coneRect);
    final conePath = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(coneRect, -math.pi / 2 - math.pi / 5.5, math.pi / 2.75, false)
      ..close();
    canvas.drawPath(conePath, conePaint);

    // Drop shadow for puck clarity.
    canvas.drawCircle(
      center.translate(0, 1.5),
      isNavigating ? 15.5 : 13.0,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    if (isNavigating) {
      // Crisp white puck + blue navigation arrow chevron.
      final outer = isNavigating ? 15.0 : 13.0;
      canvas.drawCircle(center, outer, Paint()..color = Colors.white);
      final arrow = Path()
        ..moveTo(center.dx, center.dy - 9.5)
        ..lineTo(center.dx + 7.5, center.dy + 7.5)
        ..lineTo(center.dx, center.dy + 3.2)
        ..lineTo(center.dx - 7.5, center.dy + 7.5)
        ..close();
      canvas.drawPath(arrow, Paint()..color = const Color(0xFF1A73E8));
    } else {
      // Classic blue dot with a crisp white directional pointer tip.
      final pointer = Path()
        ..moveTo(center.dx, center.dy - 17)
        ..lineTo(center.dx + 6.5, center.dy - 7)
        ..lineTo(center.dx - 6.5, center.dy - 7)
        ..close();
      canvas.drawPath(pointer, Paint()..color = const Color(0xFF1A73E8));
      canvas.drawCircle(center, 11.5, Paint()..color = Colors.white);
      canvas.drawCircle(center, 8.8, Paint()..color = const Color(0xFF1A73E8));
    }
  }

  @override
  bool shouldRepaint(covariant _NavigationArrowPainter oldDelegate) =>
      oldDelegate.isNavigating != isNavigating;
}
