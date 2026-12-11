import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/presentation/ai_chat_routes.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/waylora_bottom_nav.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';
import 'package:waylora/features/map/data/services/routing_service.dart';
import 'package:waylora/features/map/presentation/controllers/map_controller.dart';
import 'package:waylora/features/visit_list/presentation/visit_list_routes.dart';
import 'package:waylora/features/profile/profile_routes.dart';

import 'package:waylora/theme/app_theme.dart';

class MapScreen extends GetView<MapController> {
  const MapScreen({super.key});

  static const List<String> _categories = [
    'All',
    'History',
    'Museums',
    'Religious Sites',
    'Nature',
    'Shopping',
    'Food',
  ];

  // Display labels only; the English values above stay the logic values.
  static const Map<String, String> _categoryKeys = {
    'All': 'map_cat_all',
    'History': 'map_cat_history',
    'Museums': 'map_cat_museums',
    'Religious Sites': 'map_cat_religious',
    'Nature': 'map_cat_nature',
    'Shopping': 'map_cat_shopping',
    'Food': 'map_cat_food',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: WayloraBottomNav(
        currentIndex: 1,
        onTap: _onNavTap,
      ),
      body: Stack(
        children: [
          _buildMapCanvas(),
          _buildTopOverlay(),
          _buildRecenterButton(),
          _buildBottomCard(),
        ],
      ),
    );
  }

  Widget _buildMapCanvas() {
    return Obx(() {
      final sites = controller.visibleAttractions.toList();
      final selected = controller.selectedAttraction.value;
      final userLoc = controller.userLocation.value;
      final route = controller.activeRoute.value;
      final showGeofences = controller.showGeofences.value;

      return fm.FlutterMap(
        mapController: controller.flutterMapController,
        options: fm.MapOptions(
          initialCenter: selected?.coordinates ??
              userLoc ??
              MapController.defaultCenter,
          initialZoom: selected != null ? 15.0 : 13.0,
          onTap: (_, _) => controller.selectAttraction(null),
        ),
        children: [
          fm.TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.waylora',
          ),
          if (showGeofences)
            fm.CircleLayer(
              circles: [
                for (final site in sites)
                  fm.CircleMarker(
                    point: site.coordinates,
                    radius: site.geofenceRadiusMeters,
                    useRadiusInMeter: true,
                    color: (site.id == selected?.id
                        ? AppColors.accent
                        : AppColors.primary)
                        .withValues(alpha: 0.12),
                    borderColor: (site.id == selected?.id
                        ? AppColors.accent
                        : AppColors.primary)
                        .withValues(alpha: 0.45),
                    borderStrokeWidth: 1.5,
                  ),
              ],
            ),
          if (route != null && route.points.length >= 2)
            fm.PolylineLayer(
              polylines: [
                fm.Polyline(
                  points: route.points,
                  strokeWidth: 5.0,
                  color: route.isOfflineFallback
                      ? AppColors.warning
                      : AppColors.primary,
                ),
              ],
            ),
          fm.MarkerLayer(
            markers: [
              for (final site in sites)
                _buildAttractionMarker(
                  site: site,
                  isSelected: site.id == selected?.id,
                  isSaved: controller.isSavedInVisitList(site.id),
                ),
              if (userLoc != null)
                fm.Marker(
                  point: userLoc,
                  width: 28,
                  height: 28,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
    });
  }

  fm.Marker _buildAttractionMarker({
    required AttractionModel site,
    required bool isSelected,
    required bool isSaved,
  }) {
    final pinColor = isSelected
        ? AppColors.accent
        : site.isVisited
        ? AppColors.success
        : isSaved
        ? const Color(0xFF0F766E)
        : AppColors.primary;

    return fm.Marker(
      point: site.coordinates,
      width: isSelected ? 48 : 40,
      height: isSelected ? 48 : 40,
      child: GestureDetector(
        onTap: () => controller.selectAttraction(site),
        child: AnimatedScale(
          scale: isSelected ? 1.15 : 1.0,
          duration: const Duration(milliseconds: 180),
          child: Container(
            decoration: BoxDecoration(
              color: pinColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              site.isVisited
                  ? Icons.check_rounded
                  : isSaved
                  ? Icons.bookmark_rounded
                  : Icons.location_on_rounded,
              color: Colors.white,
              size: isSelected ? 24 : 20,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopOverlay() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              elevation: 3,
              shadowColor: Colors.black12,
              borderRadius: BorderRadius.circular(AppRadius.md),
              color: AppColors.surfaceWhite,
              child: TextField(
                onChanged: controller.updateSearch,
                decoration: InputDecoration(
                  hintText: 'map_search_hint'.tr,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.primary,
                  ),
                  suffixIcon: Obx(
                        () => IconButton(
                      tooltip: 'map_toggle_geofence'.tr,
                      icon: Icon(
                        controller.showGeofences.value
                            ? Icons.radar_rounded
                            : Icons.layers_clear_outlined,
                        color: controller.showGeofences.value
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      onPressed: () => controller.showGeofences.toggle(),
                    ),
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: Obx(() {
                final activeCat = controller.selectedCategory.value;
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, index) {
                    final cat = _categories[index];
                    final selected = activeCat == cat;
                    return ChoiceChip(
                      label: Text((_categoryKeys[cat] ?? cat).tr),
                      selected: selected,
                      onSelected: (_) => controller.selectCategory(cat),
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surfaceWhite,
                      labelStyle: AppTextStyles.labelMedium.copyWith(
                        color: selected
                            ? AppColors.onPrimary
                            : AppColors.textPrimary,
                      ),
                      side: BorderSide(
                        color: selected
                            ? AppColors.primary
                            : AppColors.outlineVariant,
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecenterButton() {
    return Obx(() {
      final hasSelection = controller.selectedAttraction.value != null;
      return PositionedDirectional(
        end: 16,
        bottom: hasSelection ? 235 : 24,
        child: FloatingActionButton.small(
          heroTag: 'recenter_map_fab',
          backgroundColor: AppColors.surfaceWhite,
          foregroundColor: AppColors.primary,
          onPressed: controller.recenterOnUser,
          child: const Icon(Icons.my_location_rounded),
        ),
      );
    });
  }

  Widget _buildBottomCard() {
    return Obx(() {
      final site = controller.selectedAttraction.value;
      if (site == null) return const SizedBox.shrink();

      final route = controller.activeRoute.value;
      final isSaved = controller.isSavedInVisitList(site.id);
      final liveDist = controller.distanceFromUserMeters(site);
      final isRouting = controller.isRouting.value;

      // Single unified distance/route line with inline loading feedback.
      final String statusLine;
      final Color statusColor;
      if (isRouting) {
        statusLine = '${site.category} • ${'map_calculating'.tr}';
        statusColor = AppColors.primary;
      } else if (route != null) {
        statusLine =
        '${site.category} • ${route.formattedDistance} (${route.formattedDuration})'
            '${route.isOfflineFallback ? ' • ${'map_direct'.tr}' : ''}';
        statusColor =
        route.isOfflineFallback ? AppColors.warning : AppColors.primary;
      } else if (liveDist != null) {
        final formatted = liveDist < 1000
            ? 'map_away_m'.trParams({'n': '${liveDist.round()}'})
            : 'map_away_km'.trParams(
          {'n': (liveDist / 1000).toStringAsFixed(1)},
        );
        statusLine = '${site.category} • $formatted';
        statusColor = AppColors.textSecondary;
      } else {
        statusLine = '${site.category} • ${site.subtitleCategory}';
        statusColor = AppColors.textSecondary;
      }

      return PositionedDirectional(
        start: 16,
        end: 16,
        bottom: 16,
        child: Material(
          elevation: 6,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          color: AppColors.surfaceWhite,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 58,
                        height: 58,
                        child: site.imageUrl.isEmpty
                            ? Container(
                          color: AppColors.primaryContainer,
                          child: const Icon(
                            Icons.account_balance_outlined,
                            color: AppColors.primary,
                          ),
                        )
                            : CachedNetworkImage(
                          imageUrl: site.imageUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            color: AppColors.primaryContainer,
                            child: const Icon(
                              Icons.account_balance_outlined,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            site.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AttractionsTextStyles.titleMd,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AttractionsTextStyles.bodySm.copyWith(
                              color: statusColor,
                              fontWeight: (isRouting || route != null)
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _ModeChip(
                                icon: Icons.directions_walk_rounded,
                                label: 'map_walk'.tr,
                                selected: controller.travelMode.value ==
                                    TravelMode.foot,
                                onTap: () =>
                                    controller.setTravelMode(TravelMode.foot),
                              ),
                              const SizedBox(width: 8),
                              _ModeChip(
                                icon: Icons.directions_car_rounded,
                                label: 'map_drive'.tr,
                                selected: controller.travelMode.value ==
                                    TravelMode.driving,
                                onTap: () => controller
                                    .setTravelMode(TravelMode.driving),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: AppColors.primary,
                          ),
                          onPressed: () =>
                              controller.toggleSaveAttraction(site),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () => controller.selectAttraction(null),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () => AttractionDetailsRoutes.open(site),
                        child: Text('map_details'.tr),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: isRouting
                            ? null
                            : () => controller.buildRouteTo(site),
                        icon: isRouting
                            ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                            : const Icon(Icons.directions_rounded, size: 18),
                        label: Text('map_route'.tr),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  void _onNavTap(int index) {
    if (index == 0) {
      Get.until((route) => route.settings.name == '/home');
    } else if (index == 2) {
      VisitListRoutes.open();
    } else if (index == 3) {
      AiChatRoutes.open();
    } else if (index == 4) {
      ProfileRoutes.open();
    }
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryContainer
              : AppColors.surfaceMedium,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                color: selected ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}