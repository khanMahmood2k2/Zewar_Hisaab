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
import 'shop_detail_screen.dart';

class ShopsMapScreen extends StatefulWidget {
  const ShopsMapScreen({super.key});

  @override
  State<ShopsMapScreen> createState() => _ShopsMapScreenState();
}

class _ShopsMapScreenState extends State<ShopsMapScreen> {
  final _mapController = MapController();
  final _search = TextEditingController();

  List<GoldShop> _allShops = [];
  String _selectedCity = 'All';
  bool _loading = true;
  bool _fromServer = true;
  bool _showList = false;
  bool _pickingLocation = false;
  LatLng? _pickedPoint;
  double _currentZoom = 5.5;

  @override
  void initState() {
    super.initState();
    _loadShops();
  }

  @override
  void dispose() {
    _search.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadShops() async {
    setState(() => _loading = true);
    final res = await ShopService.instance.fetchShops();
    if (!mounted) return;
    setState(() {
      _allShops = res.shops;
      _fromServer = res.fromServer;
      _loading = false;
    });
  }

  List<GoldShop> get _filteredShops {
    final query = _search.text.trim().toLowerCase();
    return _allShops.where((shop) {
      if (_selectedCity != 'All' &&
          shop.city.toLowerCase() != _selectedCity.toLowerCase()) {
        return false;
      }
      if (query.isNotEmpty) {
        return shop.name.toLowerCase().contains(query) ||
            shop.city.toLowerCase().contains(query) ||
            shop.address.toLowerCase().contains(query);
      }
      return true;
    }).toList();
  }

  void _selectCity(String city) {
    final center = ShopService.cityCenters[city];
    setState(() {
      _selectedCity = city;
      if (center != null) _currentZoom = center.zoom;
    });
    if (center != null && !_showList) {
      try {
        _mapController.move(LatLng(center.lat, center.lng), center.zoom);
      } catch (_) {}
    }
  }

  void _openShopSheet(GoldShop shop) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                          style: Theme.of(ctx).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          shop.city,
                          style: Theme.of(ctx)
                              .textTheme
                              .labelLarge
                              ?.copyWith(color: scheme.primary),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.goldTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: AppColors.goldDark,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          shop.hasRatings
                              ? '${shop.averageRating.toStringAsFixed(1)} (${shop.reviewCount})'
                              : s.newShopTag,
                          style: const TextStyle(
                            color: Color(0xFF3E2D00),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (shop.address.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(shop.address),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openShopDetails(shop);
                      },
                      icon: const Icon(Icons.reviews_outlined, size: 18),
                      label: Text(s.viewReviewsButton),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const BillCheckScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.receipt_long, size: 18),
                    label: Text(s.checkBillTitle),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openShopDetails(GoldShop shop) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => ShopDetailScreen(shop: shop)),
    );
    if (mounted) _loadShops();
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
      _pickedPoint = null;
    });
  }

  Future<void> _openAddShopDialog(LatLng point) async {
    final s = AppStrings.of(context);
    final nameCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final cities = ShopService.cityCenters.keys
        .where((c) => c != 'All')
        .toList();
    String selectedCity =
        _selectedCity != 'All' ? _selectedCity : cities.first;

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
                  '${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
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

    setState(() {
      _pickingLocation = false;
      _pickedPoint = null;
    });

    if (saved != true || name.isEmpty) return;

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
      setState(() => _allShops.add(created));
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

  Widget _buildMarker(GoldShop shop, {required bool compact}) {
    if (compact) {
      return GestureDetector(
        onTap: () {
          try {
            _mapController.move(
              LatLng(shop.latitude, shop.longitude),
              13.5,
            );
          } catch (_) {}
          _openShopSheet(shop);
        },
        child: Center(
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: shop.hasRatings ? AppColors.gold : AppColors.maroon,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 3,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => _openShopSheet(shop),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.maroon,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.goldLight, width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.star_rounded,
                  color: AppColors.goldLight,
                  size: 13,
                ),
                const SizedBox(width: 2),
                Text(
                  shop.hasRatings
                      ? shop.averageRating.toStringAsFixed(1)
                      : '•',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_drop_down,
            color: AppColors.maroon,
            size: 16,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final shops = _filteredShops;
    final initial = ShopService.cityCenters['All']!;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.shopsMapTitle),
        actions: [
          IconButton(
            tooltip: _showList ? s.mapViewLabel : s.listViewLabel,
            onPressed: () => setState(() => _showList = !_showList),
            icon: Icon(_showList ? Icons.map_outlined : Icons.list_alt_outlined),
          ),
          IconButton(
            tooltip: s.refresh,
            onPressed: _loading ? null : _loadShops,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: _pickingLocation
          ? FloatingActionButton.extended(
              onPressed: () => setState(() {
                _pickingLocation = false;
                _pickedPoint = null;
              }),
              icon: const Icon(Icons.close),
              label: Text(s.cancel),
            )
          : FloatingActionButton.extended(
              onPressed: _startAddShop,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: Text(s.addShopButton),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: s.searchShopsHint,
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final city in ShopService.cityCenters.keys)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(city == 'All' ? s.allCitiesLabel : city),
                      selected: _selectedCity == city,
                      onSelected: (_) => _selectCity(city),
                    ),
                  ),
              ],
            ),
          ),
          if (_pickingLocation)
            Container(
              width: double.infinity,
              color: AppColors.goldTint,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                s.tapMapToPlacePin,
                style: const TextStyle(
                  color: Color(0xFF3E2D00),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
            )
          else if (!_fromServer && !_loading)
            Container(
              width: double.infinity,
              color: scheme.surfaceContainerHigh,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                s.offlineShopsBanner,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          Expanded(
            child: _showList
                ? (shops.isEmpty
                    ? Center(child: Text(s.noShopsFound))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                        itemCount: shops.length,
                        itemBuilder: (context, idx) {
                          final shop = shops[idx];
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: scheme.primaryContainer,
                                child: Icon(
                                  Icons.storefront_outlined,
                                  color: scheme.primary,
                                ),
                              ),
                              title: Text(shop.name),
                              subtitle: Text(
                                '${shop.city}${shop.address.isNotEmpty ? " • ${shop.address}" : ""}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        color: AppColors.gold,
                                        size: 16,
                                      ),
                                      Text(
                                        shop.hasRatings
                                            ? shop.averageRating
                                                .toStringAsFixed(1)
                                            : '-',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '(${shop.reviewCount})',
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                              onTap: () => _openShopDetails(shop),
                            ),
                          );
                        },
                      ))
                : Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: LatLng(initial.lat, initial.lng),
                          initialZoom: initial.zoom,
                          onPositionChanged: (camera, _) {
                            final crossed =
                                (_currentZoom < 9.5) != (camera.zoom < 9.5);
                            _currentZoom = camera.zoom;
                            if (crossed && mounted) setState(() {});
                          },
                          onTap: (_, point) {
                            if (_pickingLocation) {
                              setState(() => _pickedPoint = point);
                              _openAddShopDialog(point);
                            }
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.example.zewar_hisaab',
                          ),
                          MarkerLayer(
                            markers: [
                              for (final shop in shops)
                                Marker(
                                  point: LatLng(shop.latitude, shop.longitude),
                                  width: _currentZoom < 9.5 ? 20 : 68,
                                  height: _currentZoom < 9.5 ? 20 : 44,
                                  alignment: _currentZoom < 9.5
                                      ? Alignment.center
                                      : Alignment.topCenter,
                                  child: _buildMarker(
                                    shop,
                                    compact: _currentZoom < 9.5,
                                  ),
                                ),
                              if (_pickedPoint != null)
                                Marker(
                                  point: _pickedPoint!,
                                  width: 44,
                                  height: 44,
                                  alignment: Alignment.topCenter,
                                  child: const Icon(
                                    Icons.add_location_alt,
                                    color: AppColors.goldDark,
                                    size: 40,
                                  ),
                                ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.bottomLeft,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    '© OpenStreetMap contributors',
                                    style: TextStyle(
                                      color: Colors.black87,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!_loading)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              child: Text(
                                s.shopsCountLabel(shops.length),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      if (_loading)
                        const Positioned(
                          top: 12,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Card(
                              child: Padding(
                                padding: EdgeInsets.all(8),
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ),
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
