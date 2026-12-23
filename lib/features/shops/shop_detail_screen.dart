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

class ShopDetailScreen extends StatefulWidget {
  const ShopDetailScreen({super.key, required this.shop});

  final GoldShop shop;

  @override
  State<ShopDetailScreen> createState() => _ShopDetailScreenState();
}

class _ShopDetailScreenState extends State<ShopDetailScreen> {
  final _comment = TextEditingController();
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
    _loadReviews();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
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
      final list = await ShopService.instance.fetchReviews(widget.shop.id);
      if (!mounted) return;
      setState(() {
        _reviews = list;
        _recalculateStats();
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
      final created = await ShopService.instance.submitReview(
        shopId: widget.shop.id,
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
              i <= rating.round() ? Icons.star_rounded : Icons.star_border_rounded,
              color: AppColors.gold,
              size: size,
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final pb = PocketBaseService.instance;
    final shop = widget.shop;
    final point = LatLng(shop.latitude, shop.longitude);

    return Scaffold(
      appBar: AppBar(
        title: Text(shop.name),
        actions: [
          IconButton(
            tooltip: s.refresh,
            onPressed: _loading ? null : _loadReviews,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          SizedBox(
            height: 180,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: point,
                initialZoom: 15,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.zewar_hisaab',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: point,
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_on,
                        color: AppColors.maroon,
                        size: 42,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Shop info + rating summary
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
                                    style:
                                        Theme.of(context).textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    shop.city,
                                    style: Theme.of(context)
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
                              Icon(Icons.place_outlined,
                                  size: 16, color: scheme.onSurfaceVariant),
                              const SizedBox(width: 6),
                              Expanded(child: Text(shop.address)),
                            ],
                          ),
                        ],
                        if (shop.phone.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.phone_outlined,
                                  size: 16, color: scheme.onSurfaceVariant),
                              const SizedBox(width: 6),
                              Text(shop.phone),
                            ],
                          ),
                        ],
                        const Divider(),
                        Row(
                          children: [
                            _starsRow(_avgRating, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              s.reviewCountLabel(_reviewCount),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const BillCheckScreen(),
                                ),
                              ),
                              icon: const Icon(Icons.receipt_long, size: 16),
                              label: Text(s.checkBillTitle),
                            ),
                          ],
                        ),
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
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (!pb.signedIn) ...[
                          Text(
                            s.signInToReview,
                            style: Theme.of(context).textTheme.bodySmall,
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
                  style: Theme.of(context).textTheme.titleMedium,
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
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                      ),
                                      Text(
                                        _formatDate(review.createdAt),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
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
