import 'package:material_ui/material_ui.dart';
import '../../l10n/app_strings.dart';
import '../../models/gold_shop.dart';
import '../../theme/app_colors.dart';

/// One shop in the swipeable map results. The action row can scroll on a
/// small screen or with large accessibility text.
class ShopPreview extends StatelessWidget {
  const ShopPreview(
      {super.key,
      required this.shop,
      required this.distance,
      required this.bookmark,
      required this.onRoute,
      required this.onDirections,
      required this.onDetails,
      required this.onCall,
      required this.onCollapse});
  final GoldShop shop;
  final String distance;
  final Widget bookmark;
  final VoidCallback onRoute, onDirections, onDetails, onCall, onCollapse;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final address = shop.address.trim();
    final detail =
        address.isEmpty || address.toLowerCase() == shop.city.toLowerCase()
            ? shop.city
            : address;
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 3, 5, 5),
      child: Material(
        color: scheme.surfaceContainerLow,
        elevation: 7,
        shadowColor: Colors.black38,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onDetails,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(15, 10, 10, 9),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                            gradient: AppColors.brandGradient,
                            borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.diamond_outlined,
                            color: AppColors.goldLight)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(shop.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium),
                          const SizedBox(height: 3),
                          Row(children: [
                            if (shop.hasRatings) ...[
                              const Icon(Icons.star_rounded,
                                  color: AppColors.gold, size: 16),
                              Text(
                                  '${shop.averageRating.toStringAsFixed(1)} · ',
                                  style: theme.textTheme.labelMedium),
                            ],
                            Flexible(
                                child: Text(shop.city,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall)),
                            const SizedBox(width: 6),
                            Text(distance,
                                style: theme.textTheme.labelMedium
                                    ?.copyWith(color: scheme.primary)),
                          ]),
                        ])),
                    bookmark,
                    IconButton(
                        tooltip: s.fullMap,
                        onPressed: onCollapse,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded)),
                  ]),
                  const SizedBox(height: 6),
                  Row(children: [
                    Icon(Icons.location_on_outlined,
                        size: 16, color: scheme.secondary),
                    const SizedBox(width: 5),
                    Expanded(
                        child: Text(detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall)),
                  ]),
                  const Spacer(),
                  SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        FilledButton.icon(
                            onPressed: onDirections,
                            icon:
                                const Icon(Icons.directions_rounded, size: 18),
                            label: Text(s.directionsButton),
                            style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14))),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                            onPressed: onRoute,
                            icon: const Icon(Icons.route_outlined, size: 17),
                            label: Text(s.routePreviewButton),
                            style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12))),
                        if (shop.hasPhone)
                          IconButton(
                              tooltip: s.callShopButton,
                              onPressed: onCall,
                              icon: const Icon(Icons.call_outlined, size: 21)),
                        IconButton(
                            tooltip: s.viewReviewsButton,
                            onPressed: onDetails,
                            icon: const Icon(Icons.reviews_outlined, size: 21)),
                      ])),
                ]),
          ),
        ),
      ),
    );
  }
}
