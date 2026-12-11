import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class RecommendedCard extends StatelessWidget {
  final AttractionModel attraction;
  final VoidCallback? onTap;

  const RecommendedCard({super.key, required this.attraction, this.onTap});

  String _categoryLabel(String category) {
    final translated = 'category_$category'.tr;
    return translated == 'category_$category' ? category : translated;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = (screenWidth * 0.68).clamp(220.0, 280.0);

    return SizedBox(
      width: cardWidth,
      child: Material(
        color: AttractionsColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AttractionsColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    SizedBox(
                      height: 140,
                      width: double.infinity,
                      child: CachedNetworkImage(
                        imageUrl: attraction.imageUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 560,
                        placeholder: (_, __) => Container(
                          color: AttractionsColors.surfaceContainerLow,
                        ),
                        errorWidget: (_, __, ___) => Container(
                          color: AttractionsColors.surfaceContainerLow,
                          child: const Icon(
                            Icons.image_not_supported_outlined,
                            color: AttractionsColors.outline,
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 10,
                      start: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AttractionsColors.surfaceContainerLowest
                              .withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _categoryLabel(attraction.category),
                          style: AttractionsTextStyles.labelSm.copyWith(
                            color: AttractionsColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        attraction.name,
                        style: AttractionsTextStyles.titleMd,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'home_distance_away'.trParams({
                              'distance': attraction.formattedDistance,
                            }),
                            style: AttractionsTextStyles.bodySm,
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: AttractionsColors.accent,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                attraction.rating.toStringAsFixed(1),
                                style: AttractionsTextStyles.labelMd,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
