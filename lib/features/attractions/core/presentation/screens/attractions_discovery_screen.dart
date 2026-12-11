import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/presentation/controllers/attractions_controller.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/category_chips_bar.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/nearby_attraction_tile.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/search_bar_widget.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class AttractionsDiscoveryScreen extends GetView<AttractionsController> {
  final bool autofocusSearch;
  final ValueChanged<AttractionModel>? onAttractionTap;

  const AttractionsDiscoveryScreen({
    super.key,
    this.autofocusSearch = false,
    this.onAttractionTap,
  });

  void _handleAttractionTap(AttractionModel attraction) {
    if (onAttractionTap != null) {
      onAttractionTap!(attraction);
      return;
    }
    Get.snackbar(
      attraction.name,
      'home_category_distance_away'.trParams({
        'category': attraction.subtitleCategory,
        'distance': attraction.formattedDistance,
      }),
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AttractionsColors.onSurface,
      colorText: AttractionsColors.onPrimary,
      margin: const EdgeInsets.all(16),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AttractionsColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar with Back button + Title + Reset
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => Get.back(),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AttractionsColors.surfaceContainerLowest,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AttractionsColors.outlineVariant,
                        ),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: AttractionsColors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'home_discover_attractions'.tr,
                      style: AttractionsTextStyles.headlineMd,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: controller.resetFilters,
                    style: TextButton.styleFrom(
                      foregroundColor: AttractionsColors.primary,
                    ),
                    child: Text(
                      'home_reset'.tr,
                      style: AttractionsTextStyles.labelMd.copyWith(
                        color: AttractionsColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Live Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Obx(
                    () => SearchBarWidget(
                  controller: controller.searchTextController,
                  autofocus: autofocusSearch,
                  onChanged: controller.updateSearchQuery,
                  showClearButton: controller.searchQuery.value.isNotEmpty,
                  onClear: controller.clearSearch,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Category Chips
            Obx(
                  () => CategoryChipsBar(
                categories: AttractionsController.categories,
                selectedCategory: controller.selectedCategory.value,
                onSelected: controller.selectCategory,
              ),
            ),
            const SizedBox(height: 12),

            // Quick Filters (Open Now, Indoor, Sort)
            SizedBox(
              height: 36,
              child: Obx(
                    () => ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _QuickFilterPill(
                      label: 'home_open_now'.tr,
                      icon: Icons.schedule_rounded,
                      selected: controller.openNowOnly.value,
                      onTap: controller.toggleOpenNow,
                    ),
                    const SizedBox(width: 8),
                    _QuickFilterPill(
                      label: 'home_indoor_cool'.tr,
                      icon: Icons.ac_unit_rounded,
                      selected: controller.indoorOnly.value,
                      onTap: controller.toggleIndoorOnly,
                    ),
                    const SizedBox(width: 8),
                    _QuickFilterPill(
                      label:
                      controller.sortBy.value == AttractionSortBy.distance
                          ? 'home_sort_nearest'.tr
                          : 'home_sort_top_rated'.tr,
                      icon: Icons.swap_vert_rounded,
                      selected:
                      controller.sortBy.value == AttractionSortBy.rating,
                      onTap: () {
                        final next =
                        controller.sortBy.value == AttractionSortBy.distance
                            ? AttractionSortBy.rating
                            : AttractionSortBy.distance;
                        controller.setSortBy(next);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Results Count + List
            Expanded(
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AttractionsColors.primary,
                    ),
                  );
                }

                final results = controller.discoveryResults;

                if (results.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.explore_off_outlined,
                            size: 48,
                            color: AttractionsColors.outline,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'home_no_places_match'.tr,
                            style: AttractionsTextStyles.titleMd,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'home_try_clearing'.tr,
                            style: AttractionsTextStyles.bodySm,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: controller.resetFilters,
                            style: FilledButton.styleFrom(
                              backgroundColor: AttractionsColors.primary,
                              foregroundColor: AttractionsColors.onPrimary,
                              shape: const StadiumBorder(),
                            ),
                            child: Text('home_reset_filters'.tr),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        (results.length == 1 ? 'home_place_found' : 'home_places_found')
                            .trParams({'n': '${results.length}'}),
                        style: AttractionsTextStyles.bodySm,
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final place = results[index];
                          return NearbyAttractionTile(
                            attraction: place,
                            onTap: () => _handleAttractionTap(place),
                          );
                        },
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickFilterPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _QuickFilterPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AttractionsColors.primaryContainer
          : AttractionsColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AttractionsColors.primary
                  : AttractionsColors.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected
                    ? AttractionsColors.onPrimaryContainer
                    : AttractionsColors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AttractionsTextStyles.labelSm.copyWith(
                  color: selected
                      ? AttractionsColors.onPrimaryContainer
                      : AttractionsColors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
