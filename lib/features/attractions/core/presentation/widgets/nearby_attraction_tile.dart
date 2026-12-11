import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class NearbyAttractionTile extends StatelessWidget {
  final AttractionModel attraction;
  final VoidCallback? onTap;

  const NearbyAttractionTile({super.key, required this.attraction, this.onTap});

  Widget _buildCategoryFallback() {
    return Container(
      color: attraction.categoryColor.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Icon(
        attraction.categoryIcon,
        color: attraction.categoryColor,
        size: 32,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context).ceil();

    return Material(
      color: AttractionsColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AttractionsColors.outlineVariant),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 80,
                  height: 80,
                  child: attraction.imageUrl.isEmpty
                      ? _buildCategoryFallback()
                      : CachedNetworkImage(
                    imageUrl: attraction.imageUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 200 * devicePixelRatio,
                    placeholder: (_, __) => Container(
                      color: AttractionsColors.surfaceContainerLow,
                    ),
                    errorWidget: (_, __, ___) => _buildCategoryFallback(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            attraction.name,
                            style: AttractionsTextStyles.titleSm,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.star_rounded,
                          color: AttractionsColors.accent,
                          size: 15,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          attraction.rating.toStringAsFixed(1),
                          style: AttractionsTextStyles.labelSm,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${attraction.subtitleCategory} • ${attraction.formattedDistance}',
                      style: AttractionsTextStyles.bodySm,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _StatusBadge(isOpenNow: attraction.isOpenNow),
                        if (attraction.isIndoor) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AttractionsColors.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Indoor',
                              style: AttractionsTextStyles.labelSm.copyWith(
                                color: AttractionsColors.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final bool isOpenNow;

  const _StatusBadge({required this.isOpenNow});

  @override
  Widget build(BuildContext context) {
    final bgColor = isOpenNow
        ? AttractionsColors.successContainer
        : AttractionsColors.errorContainer;
    final fgColor = isOpenNow
        ? AttractionsColors.onSuccessContainer
        : AttractionsColors.onErrorContainer;
    final dotColor = isOpenNow
        ? AttractionsColors.success
        : AttractionsColors.error;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            isOpenNow ? 'Open now' : 'Closed',
            style: AttractionsTextStyles.labelSm.copyWith(color: fgColor),
          ),
        ],
      ),
    );
  }
}