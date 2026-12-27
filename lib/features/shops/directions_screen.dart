import 'dart:async';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n/app_strings.dart';
import '../../models/gold_shop.dart';
import '../../services/shop_service.dart';
import '../../theme/app_colors.dart';
import 'map_tiles.dart';

class DirectionsResult {
  const DirectionsResult({
    required this.route,
    required this.mode,
    required this.startNav,
    required this.fromLocation,
    required this.fromText,
    required this.toLocation,
    required this.toText,
  });

  final ShopRouteResult route;
  final TravelMode mode;
  final bool startNav;
  final LatLng fromLocation;
  final String fromText;
  final LatLng toLocation;
  final String toText;
}

class DirectionsScreen extends StatefulWidget {
  const DirectionsScreen({
    super.key,
    this.initialFrom,
    this.initialFromText,
    this.initialTo,
    this.initialToText,
    this.userGps,
    this.allShops = const [],
  });

  final LatLng? initialFrom;
  final String? initialFromText;
  final LatLng? initialTo;
  final String? initialToText;
  final UserGpsLocation? userGps;
  final List<GoldShop> allShops;

  @override
  State<DirectionsScreen> createState() => _DirectionsScreenState();
}

class _DirectionsScreenState extends State<DirectionsScreen> {
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;
  final _fromFocus = FocusNode();
  final _toFocus = FocusNode();

  LatLng? _fromPoint;
  String _fromLabel = '';
  LatLng? _toPoint;
  String _toLabel = '';

  UserGpsLocation? _userGps;
  bool _locatingGps = false;

  TravelMode _mode = TravelMode.driving;
  List<ShopRouteResult> _routes = [];
  int _selectedRouteIndex = 0;
  bool _loadingRoutes = false;
  String? _error;

  List<PlaceSuggestion> _suggestions = [];
  bool _searchingPlaces = false;
  Timer? _debounceTimer;
  String _activeSearchField = ''; // 'from' or 'to'
  bool _hasTypedInActiveField = false;

  int? _expandedStepRouteIndex;

  @override
  void initState() {
    super.initState();
    _userGps = widget.userGps;

    // Respect an explicitly passed custom origin first; otherwise fall back to GPS.
    if (widget.initialFrom != null) {
      _fromPoint = widget.initialFrom;
      _fromLabel = widget.initialFromText ?? 'Selected location';
    } else if (_userGps != null) {
      _fromPoint = _userGps!.point;
      _fromLabel = widget.initialFromText ?? 'Your location';
    } else {
      _fromLabel = '';
    }

    if (widget.initialTo != null) {
      _toPoint = widget.initialTo;
      _toLabel = widget.initialToText ?? 'Destination';
    } else {
      _toLabel = '';
    }

    _fromCtrl = TextEditingController(text: _fromLabel);
    _toCtrl = TextEditingController(text: _toLabel);

    _fromFocus.addListener(() {
      if (_fromFocus.hasFocus) {
        setState(() {
          _activeSearchField = 'from';
          _hasTypedInActiveField = false;
          _suggestions = [];
        });
      }
    });

    _toFocus.addListener(() {
      if (_toFocus.hasFocus) {
        setState(() {
          _activeSearchField = 'to';
          _hasTypedInActiveField = false;
          _suggestions = [];
        });
      }
    });

    _fetchRoutesIfReady();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _fromFocus.dispose();
    _toFocus.dispose();
    super.dispose();
  }

  Future<void> _fetchRoutesIfReady() async {
    if (_fromPoint == null || _toPoint == null) return;
    setState(() {
      _loadingRoutes = true;
      _error = null;
      _routes = [];
    });

    try {
      final routes = await ShopService.instance.fetchRoutes(
        from: _fromPoint!,
        to: _toPoint!,
        mode: _mode,
      );
      if (mounted) {
        setState(() {
          _routes = routes;
          _selectedRouteIndex = 0;
          _loadingRoutes = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to calculate route: $e';
          _loadingRoutes = false;
        });
      }
    }
  }

  void _onSearchChanged(String text) {
    _hasTypedInActiveField = true;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      if (text.trim().length < 2) {
        setState(() {
          _suggestions = [];
          _searchingPlaces = false;
        });
        return;
      }
      setState(() => _searchingPlaces = true);
      final list = await ShopService.instance.searchPlacesInPakistan(text);
      if (mounted) {
        setState(() {
          _suggestions = list;
          _searchingPlaces = false;
        });
      }
    });
  }

  void _swapFromAndTo() {
    setState(() {
      final tempPt = _fromPoint;
      _fromPoint = _toPoint;
      _toPoint = tempPt;

      final tempTxt = _fromCtrl.text;
      _fromCtrl.text = _toCtrl.text;
      _toCtrl.text = tempTxt;

      _suggestions = [];
      _activeSearchField = '';
      _hasTypedInActiveField = false;
    });
    _fetchRoutesIfReady();
  }

  void _selectSuggestion(PlaceSuggestion suggestion) {
    FocusScope.of(context).unfocus();
    setState(() {
      if (_activeSearchField == 'from') {
        _fromPoint = suggestion.point;
        _fromCtrl.text = suggestion.title;
      } else {
        _toPoint = suggestion.point;
        _toCtrl.text = suggestion.title;
      }
      _suggestions = [];
      _activeSearchField = '';
      _hasTypedInActiveField = false;
    });
    _fetchRoutesIfReady();
  }

  void _selectShopSuggestion(GoldShop shop) {
    FocusScope.of(context).unfocus();
    setState(() {
      if (_activeSearchField == 'from') {
        _fromPoint = shop.point;
        _fromCtrl.text = shop.name;
      } else {
        _toPoint = shop.point;
        _toCtrl.text = shop.name;
      }
      _suggestions = [];
      _activeSearchField = '';
      _hasTypedInActiveField = false;
    });
    _fetchRoutesIfReady();
  }

  Future<void> _selectCurrentGpsAsField(String field) async {
    final s = AppStrings.of(context);
    var gps = _userGps;
    if (gps == null) {
      setState(() => _locatingGps = true);
      gps = await ShopService.instance
          .getCurrentLocation(requestPermission: true);
      if (!mounted) return;
      setState(() => _locatingGps = false);
      if (gps == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.locationUnavailableMsg)),
        );
        return;
      }
      _userGps = gps;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      if (field == 'from') {
        _fromPoint = gps!.point;
        _fromCtrl.text = s.yourLocationLabel;
      } else {
        _toPoint = gps!.point;
        _toCtrl.text = s.yourLocationLabel;
      }
      _suggestions = [];
      _activeSearchField = '';
      _hasTypedInActiveField = false;
    });
    _fetchRoutesIfReady();
  }

  Future<void> _pickOnMap(String field) async {
    FocusScope.of(context).unfocus();
    final initial = field == 'from'
        ? (_fromPoint ?? _userGps?.point ?? _toPoint ?? const LatLng(31.5497, 74.3436))
        : (_toPoint ?? _userGps?.point ?? _fromPoint ?? const LatLng(31.5497, 74.3436));
    final picked = await Navigator.push<({LatLng point, String label})>(
      context,
      MaterialPageRoute(
        builder: (_) => _MapLocationPickerPage(
          initialCenter: initial,
          isStart: field == 'from',
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (field == 'from') {
        _fromPoint = picked.point;
        _fromCtrl.text = picked.label;
      } else {
        _toPoint = picked.point;
        _toCtrl.text = picked.label;
      }
      _suggestions = [];
      _activeSearchField = '';
      _hasTypedInActiveField = false;
    });
    _fetchRoutesIfReady();
    // Flutter restores focus to the previous field after the picker closes;
    // drop it again so the keyboard does not cover the route results.
    for (final delay in const [0, 350]) {
      Future<void>.delayed(Duration(milliseconds: delay), () {
        if (!mounted) return;
        FocusManager.instance.primaryFocus?.unfocus();
        if (_activeSearchField.isNotEmpty) {
          setState(() => _activeSearchField = '');
        }
      });
    }
  }

  void _finishSelection({required bool startNav}) {
    if (_routes.isEmpty || _fromPoint == null || _toPoint == null) return;
    final selectedRoute = _routes[_selectedRouteIndex];
    Navigator.of(context).pop(
      DirectionsResult(
        route: selectedRoute,
        mode: _mode,
        startNav: startNav,
        fromLocation: _fromPoint!,
        fromText: _fromCtrl.text.isEmpty ? 'Start' : _fromCtrl.text,
        toLocation: _toPoint!,
        toText: _toCtrl.text.isEmpty ? 'Destination' : _toCtrl.text,
      ),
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
          : (step.isDepart ? Icons.my_location_rounded : Icons.straight_rounded),
    };
    return Icon(iconData, size: size, color: color ?? AppColors.maroon);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';

    final matchingShops = !_hasTypedInActiveField
        ? const <GoldShop>[]
        : widget.allShops.where((shop) {
            final q =
                (_activeSearchField == 'from' ? _fromCtrl.text : _toCtrl.text)
                    .trim()
                    .toLowerCase();
            if (q.isEmpty) return false;
            return shop.name.toLowerCase().contains(q) ||
                shop.city.toLowerCase().contains(q) ||
                shop.address.toLowerCase().contains(q);
          }).take(4).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(s.directionsButton),
        elevation: 0,
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Header Search & Mode bar container
            Material(
              elevation: 3,
              color: theme.colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                color: Colors.blueAccent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Container(
                              width: 2,
                              height: 32,
                              color: theme.dividerColor,
                            ),
                            const Icon(
                              Icons.location_on_rounded,
                              size: 16,
                              color: AppColors.maroon,
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            children: [
                              TextField(
                                controller: _fromCtrl,
                                focusNode: _fromFocus,
                                onChanged: _onSearchChanged,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                decoration: InputDecoration(
                                  hintText: s.chooseStartHint,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  filled: true,
                                  fillColor: theme.brightness == Brightness.dark
                                      ? Colors.grey.shade900
                                      : Colors.grey.shade100,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide.none,
                                  ),
                                  suffixIcon: _fromCtrl.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.close_rounded, size: 18),
                                          onPressed: () {
                                            _fromCtrl.clear();
                                            setState(() {
                                              _fromPoint = null;
                                              _routes = [];
                                            });
                                          },
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _toCtrl,
                                focusNode: _toFocus,
                                onChanged: _onSearchChanged,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                decoration: InputDecoration(
                                  hintText: s.searchStartHint,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  filled: true,
                                  fillColor: theme.brightness == Brightness.dark
                                      ? Colors.grey.shade900
                                      : Colors.grey.shade100,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide.none,
                                  ),
                                  suffixIcon: _toCtrl.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.close_rounded, size: 18),
                                          onPressed: () {
                                            _toCtrl.clear();
                                            setState(() {
                                              _toPoint = null;
                                              _routes = [];
                                            });
                                          },
                                        )
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: s.swapTooltip,
                          icon: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer.withAlpha(80),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.swap_vert_rounded,
                              color: AppColors.maroon,
                            ),
                          ),
                          onPressed: _swapFromAndTo,
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildModeChip(
                          mode: TravelMode.driving,
                          icon: Icons.directions_car_rounded,
                          label: s.drivingModeLabel,
                        ),
                        _buildModeChip(
                          mode: TravelMode.cycling,
                          icon: Icons.two_wheeler_rounded,
                          label: s.bikeModeLabel,
                        ),
                        _buildModeChip(
                          mode: TravelMode.walking,
                          icon: Icons.directions_walk_rounded,
                          label: s.walkingModeLabel,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: Stack(
                children: [
                  _buildRoutesView(s, theme, isUrdu),

                  if (_activeSearchField.isNotEmpty)
                    Positioned.fill(
                      child: Container(
                        color: theme.scaffoldBackgroundColor,
                        child: ListView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.blueAccent,
                                radius: 16,
                                child: _locatingGps
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.my_location_rounded,
                                        size: 18, color: Colors.white),
                              ),
                              title: Text(s.yourLocationLabel,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                isUrdu
                                    ? 'موجودہ GPS مقام'
                                    : 'Current GPS position',
                              ),
                              onTap: _locatingGps
                                  ? null
                                  : () => _selectCurrentGpsAsField(
                                      _activeSearchField),
                            ),
                            ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    AppColors.maroon.withAlpha(30),
                                radius: 16,
                                child: const Icon(Icons.map_outlined,
                                    size: 18, color: AppColors.maroon),
                              ),
                              title: Text(
                                isUrdu
                                    ? 'نقشے پر مقام منتخب کریں'
                                    : 'Choose on map',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                isUrdu
                                    ? 'پن رکھنے کے لیے نقشہ گھمائیں'
                                    : 'Move the map to drop a pin',
                              ),
                              onTap: () => _pickOnMap(_activeSearchField),
                            ),
                            const Divider(height: 8),
                            if (_searchingPlaces)
                              const Padding(
                                padding: EdgeInsets.all(16.0),
                                child: Center(child: CircularProgressIndicator()),
                              ),
                            if (matchingShops.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 6),
                                child: Text(
                                  'Gold Shops',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                              ),
                              for (final shop in matchingShops)
                                ListTile(
                                  leading: const Icon(Icons.storefront_rounded,
                                      color: AppColors.maroon),
                                  title: Text(shop.name),
                                  subtitle: Text(shop.address.isNotEmpty
                                      ? shop.address
                                      : shop.city),
                                  onTap: () => _selectShopSuggestion(shop),
                                ),
                            ],
                            if (_suggestions.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 6),
                                child: Text(
                                  s.placesInPakistanHeading,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                              ),
                              for (final suggestion in _suggestions)
                                ListTile(
                                  leading: const Icon(Icons.location_on_outlined,
                                      color: Colors.grey),
                                  title: Text(suggestion.title),
                                  subtitle: Text(
                                    suggestion.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () => _selectSuggestion(suggestion),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            if (_routes.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(20),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _finishSelection(startNav: false),
                        icon: const Icon(Icons.map_rounded),
                        label: Text(s.routePreviewButton),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _finishSelection(startNav: true),
                        icon: const Icon(Icons.navigation_rounded),
                        label: Text(s.startNavButton),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.maroon,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeChip({
    required TravelMode mode,
    required IconData icon,
    required String label,
  }) {
    final selected = _mode == mode;
    final theme = Theme.of(context);
    return ChoiceChip(
      showCheckmark: false,
      selected: selected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 18,
            color: selected ? Colors.white : theme.colorScheme.onSurface,
          ),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
      selectedColor: AppColors.maroon,
      labelStyle: TextStyle(
        fontWeight: FontWeight.bold,
        color: selected ? Colors.white : theme.colorScheme.onSurface,
      ),
      onSelected: (val) {
        if (val) {
          setState(() {
            _mode = mode;
          });
          _fetchRoutesIfReady();
        }
      },
    );
  }

  Widget _buildRoutesView(AppStrings s, ThemeData theme, bool isUrdu) {
    if (_fromPoint == null || _toPoint == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.route_rounded, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(
                'Enter start & destination to see available routes',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    if (_loadingRoutes) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.maroon),
            SizedBox(height: 16),
            Text('Fetching OSRM routes & traffic estimates...'),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            _error!,
            style: const TextStyle(color: Colors.red),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (_routes.isEmpty) {
      return Center(
        child: Text(s.noRouteFound),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _routes.length,
      itemBuilder: (context, index) {
        final route = _routes[index];
        final isSelected = index == _selectedRouteIndex;
        final isExpanded = _expandedStepRouteIndex == index;

        final badgeText = index == 0 ? s.fastestRouteLabel : '${s.alternativeRouteLabel} ${index + 1}';
        final roadSummary = route.summary.isNotEmpty
            ? s.viaRoad(route.summary)
            : s.trafficNote;

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          elevation: isSelected ? 3 : 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: isSelected
                ? const BorderSide(color: AppColors.maroon, width: 2)
                : BorderSide(color: theme.dividerColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() {
                _selectedRouteIndex = index;
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 4, right: 8),
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected ? AppColors.maroon : Colors.transparent,
                          border: Border.all(
                            color: isSelected ? AppColors.maroon : Colors.grey,
                            width: 2,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: index == 0
                                        ? Colors.green.shade100
                                        : Colors.blue.shade100,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: index == 0
                                          ? Colors.green.shade900
                                          : Colors.blue.shade900,
                                    ),
                                  ),
                                ),
                                if (route.isEstimate) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Offline',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  route.formattedDuration,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.maroon,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '(${route.formattedDistance})',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textTheme.bodyMedium?.color,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${s.arriveAtLabel(route.arrivalTime())} · $roadSummary',
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.textTheme.bodySmall?.color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (route.steps.isNotEmpty) ...[
                    const Divider(height: 20),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _expandedStepRouteIndex = isExpanded ? null : index;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.format_list_bulleted_rounded,
                                size: 18, color: AppColors.maroon),
                            const SizedBox(width: 8),
                            Text(
                              '${s.stepsButton} (${route.steps.length})',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.maroon,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: AppColors.maroon,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isExpanded) ...[
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: theme.brightness == Brightness.dark
                              ? Colors.grey.shade900
                              : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          children: [
                            for (int i = 0; i < route.steps.length; i++) ...[
                              if (i > 0) const Divider(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  _buildManeuverIcon(route.steps[i]),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      route.steps[i].instruction(urdu: isUrdu),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (route.steps[i].distanceMeters > 0)
                                    Text(
                                      GoldShop.formatDistance(
                                          route.steps[i].distanceMeters),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: theme.textTheme.bodySmall?.color,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Full-screen crosshair map picker for choosing a custom start or destination
/// point directly on the map (Google Maps "Choose on map" style).
class _MapLocationPickerPage extends StatefulWidget {
  const _MapLocationPickerPage({
    required this.initialCenter,
    required this.isStart,
  });

  final LatLng initialCenter;
  final bool isStart;

  @override
  State<_MapLocationPickerPage> createState() => _MapLocationPickerPageState();
}

class _MapLocationPickerPageState extends State<_MapLocationPickerPage> {
  final _mapController = MapController();
  late LatLng _center = widget.initialCenter;
  Timer? _debounce;
  bool _resolving = false;
  String _address = '';

  @override
  void initState() {
    super.initState();
    _resolve(_center);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _onPositionChanged(MapCamera camera) {
    _center = camera.center;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _resolve(_center);
    });
  }

  Future<void> _resolve(LatLng point) async {
    setState(() => _resolving = true);
    final res = await ShopService.instance
        .reverseGeocode(point.latitude, point.longitude);
    if (!mounted) return;
    setState(() {
      _resolving = false;
      _address = res.address.isNotEmpty ? res.address : res.city;
    });
  }

  void _confirm() {
    final fallback =
        '${_center.latitude.toStringAsFixed(4)}, ${_center.longitude.toStringAsFixed(4)}';
    Navigator.of(context).pop((
      point: _center,
      label: _address.isNotEmpty ? _address : fallback,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';
    final title = widget.isStart
        ? (isUrdu ? 'روانگی کا مقام منتخب کریں' : 'Choose start location')
        : (isUrdu ? 'منزل منتخب کریں' : 'Choose destination');
    final pinColor = widget.isStart ? Colors.green.shade700 : AppColors.maroon;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.initialCenter,
              initialZoom: 14.5,
              onPositionChanged: (camera, _) => _onPositionChanged(camera),
            ),
            children: [
              ...buildBaseTileLayers(defaultMapStyle(theme.brightness)),
            ],
          ),
          // Fixed center crosshair pin
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 36),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 46,
                  color: pinColor,
                  shadows: const [
                    Shadow(color: Colors.black38, blurRadius: 8),
                  ],
                ),
              ),
            ),
          ),
          // Bottom confirmation card
          Positioned(
            left: 14,
            right: 14,
            bottom: 18,
            child: SafeArea(
              top: false,
              child: Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(16),
                color: theme.colorScheme.surface,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.place_rounded, color: pinColor, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _resolving
                                  ? (isUrdu
                                      ? 'پتہ تلاش کیا جا رہا ہے...'
                                      : 'Finding address...')
                                  : (_address.isNotEmpty
                                      ? _address
                                      : '${_center.latitude.toStringAsFixed(4)}, ${_center.longitude.toStringAsFixed(4)}'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _confirm,
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                          isUrdu ? 'یہ مقام استعمال کریں' : 'Use this location',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.maroon,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
