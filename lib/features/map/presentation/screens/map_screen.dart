import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/waylora_bottom_nav.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';
import 'package:waylora/features/map/data/services/routing_service.dart';
import 'package:waylora/features/map/presentation/controllers/map_controller.dart';
import 'package:waylora/core/navigation/main_tabs.dart';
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
          // Fade the map out behind the status bar so the clock stays readable.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.paddingOf(context).top + 24,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white, Color(0xE6FFFFFF), Color(0x00FFFFFF)],
                    stops: [0, 0.6, 1],
                  ),
                ),
              ),
            ),
          ),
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
                        : site.categoryColor)
                        .withValues(alpha: 0.12),
                    borderColor: (site.id == selected?.id
                        ? AppColors.accent
                        : site.categoryColor)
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
                  isSaved: site.isInVisitList ||
                      controller.isSavedInVisitList(site.id),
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
    final isVisited = isSaved && site.isVisited;
    final pinColor = isSelected
        ? AppColors.accent
        : isVisited
        ? AppColors.success
        : site.categoryColor;

    return fm.Marker(
      point: site.coordinates,
      width: isSelected ? 50 : 42,
      height: isSelected ? 50 : 42,
      child: GestureDetector(
        onTap: () => controller.selectAttraction(site),
        child: AnimatedScale(
          scale: isSelected ? 1.15 : 1.0,
          duration: const Duration(milliseconds: 180),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: isSelected ? 46 : 38,
                height: isSelected ? 46 : 38,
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
                  site.categoryIcon,
                  color: Colors.white,
                  size: isSelected ? 22 : 18,
                ),
              ),
              if (isSaved)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: isVisited
                          ? AppColors.success
                          : const Color(0xFF0F766E),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Icon(
                      isVisited
                          ? Icons.check_rounded
                          : Icons.bookmark_rounded,
                      color: Colors.white,
                      size: 9,
                    ),
                  ),
                ),
            ],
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
              // Keeps the themed text-field fill inside the rounded corners.
              clipBehavior: Clip.antiAlias,
              child: TextField(
                onChanged: controller.updateSearch,
                decoration: InputDecoration(
                  filled: false,
                  hintText: 'Search Cairo & Giza sites...',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.primary,
                  ),
                  suffixIcon: Obx(
                        () => IconButton(
                      tooltip: 'Toggle geofence rings',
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
                  // Chips scroll off the screen edge instead of being cut early.
                  clipBehavior: Clip.none,
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, index) {
                    final cat = _categories[index];
                    final selected = activeCat == cat;
                    return ChoiceChip(
                      label: Text(cat),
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
      return Positioned(
        right: 16,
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
      final isSaved =
          site.isInVisitList || controller.isSavedInVisitList(site.id);
      final liveDist = controller.distanceFromUserMeters(site);
      final isRouting = controller.isRouting.value;

      // Single unified distance/route line with inline loading feedback.
      final String statusLine;
      final Color statusColor;
      if (isRouting) {
        statusLine = '${site.category} • Calculating route...';
        statusColor = AppColors.primary;
      } else if (route != null) {
        statusLine =
        '${site.category} • ${route.formattedDistance} (${route.formattedDuration})'
            '${route.isOfflineFallback ? ' • Direct' : ''}';
        statusColor =
        route.isOfflineFallback ? AppColors.warning : AppColors.primary;
      } else if (liveDist != null) {
        final formatted = liveDist < 1000
            ? '${liveDist.round()} m away'
            : '${(liveDist / 1000).toStringAsFixed(1)} km away';
        statusLine = '${site.category} • $formatted';
        statusColor = AppColors.textSecondary;
      } else {
        statusLine = '${site.category} • ${site.subtitleCategory}';
        statusColor = AppColors.textSecondary;
      }

      Widget categoryFallback() {
        return Container(
          color: site.categoryColor.withValues(alpha: 0.14),
          child: Icon(
            site.categoryIcon,
            color: site.categoryColor,
            size: 28,
          ),
        );
      }

      return Positioned(
        left: 16,
        right: 16,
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
                            ? categoryFallback()
                            : CachedNetworkImage(
                          imageUrl: site.imageUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => categoryFallback(),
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
                                label: 'Walk',
                                selected: controller.travelMode.value ==
                                    TravelMode.foot,
                                onTap: () =>
                                    controller.setTravelMode(TravelMode.foot),
                              ),
                              const SizedBox(width: 8),
                              _ModeChip(
                                icon: Icons.directions_car_rounded,
                                label: 'Drive',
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
                        child: const Text('Details'),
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
                        label: const Text('Route'),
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

  void _onNavTap(int index) =>
      MainTabs.go(index, from: WayloraBottomNav.mapIndex);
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