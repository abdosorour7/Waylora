import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/presentation/controllers/attractions_controller.dart';
import 'package:waylora/features/attractions/core/presentation/screens/attractions_discovery_screen.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/category_chips_bar.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/home_header.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/nearby_attraction_tile.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/recommended_card.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/search_bar_widget.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/waylora_bottom_nav.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/weather_banner.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class HomeScreen extends GetView<AttractionsController> {
  final ValueChanged<AttractionModel>? onAttractionTap;
  final ValueChanged<int>? onNavTap;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onProfileTap;

  /// Opens the AI trip assistant; the button is hidden when null.
  final VoidCallback? onAssistantTap;

  const HomeScreen({
    super.key,
    this.onAttractionTap,
    this.onNavTap,
    this.onNotificationTap,
    this.onProfileTap,
    this.onAssistantTap,
  });

  void _openDiscovery({
    bool autofocusSearch = false,
    bool indoorPreset = false,
  }) {
    if (indoorPreset) {
      controller.applyIndoorWeatherPreset();
    }
    Get.to(
          () => AttractionsDiscoveryScreen(
        autofocusSearch: autofocusSearch,
        onAttractionTap: onAttractionTap,
      ),
    );
  }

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
      bottomNavigationBar: WayloraBottomNav(currentIndex: 0, onTap: onNavTap),
      floatingActionButton: onAssistantTap == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'ai-assistant',
              onPressed: onAssistantTap,
              backgroundColor: AttractionsColors.primary,
              foregroundColor: AttractionsColors.onPrimary,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('Plan a trip'),
            ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AttractionsColors.primary,
          onRefresh: controller.loadInitialAttractions,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                sliver: SliverToBoxAdapter(
                  child: HomeHeader(
                    onNotificationTap: onNotificationTap,
                    onProfileTap: onProfileTap,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: SearchBarWidget(
                    readOnly: true,
                    onTap: () => _openDiscovery(autofocusSearch: true),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Obx(() {
                    final weather = controller.currentWeather.value;
                    return WeatherBanner(
                      weather: weather,
                      onTap: () => _openDiscovery(
                        indoorPreset: weather?.suggestIndoor ?? true,
                      ),
                    );
                  }),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
              SliverToBoxAdapter(
                child: Obx(
                      () => CategoryChipsBar(
                    categories: AttractionsController.categories,
                    selectedCategory: controller.selectedCategory.value,
                    onSelected: controller.selectCategory,
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'home_recommended_for_you'.tr,
                        style: AttractionsTextStyles.headlineMd,
                      ),
                      TextButton(
                        onPressed: () => _openDiscovery(),
                        style: TextButton.styleFrom(
                          foregroundColor: AttractionsColors.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'home_see_all'.tr,
                          style: AttractionsTextStyles.labelMd.copyWith(
                            color: AttractionsColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              SliverToBoxAdapter(
                child: Obx(() {
                  if (controller.isLoading.value &&
                      controller.allAttractions.isEmpty) {
                    return const SizedBox(
                      height: 222,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AttractionsColors.primary,
                        ),
                      ),
                    );
                  }

                  final recommended = controller.homeRecommended;
                  if (recommended.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 20,
                      ),
                      child: Text(
                        'home_no_recommended'.tr,
                        style: AttractionsTextStyles.bodyMd.copyWith(
                          color: AttractionsColors.onSurfaceVariant,
                        ),
                      ),
                    );
                  }

                  return SizedBox(
                    height: 222,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: recommended.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final place = recommended[index];
                        return RecommendedCard(
                          attraction: place,
                          onTap: () => _handleAttractionTap(place),
                        );
                      },
                    ),
                  );
                }),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'home_nearby_now'.tr,
                    style: AttractionsTextStyles.headlineMd,
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              Obx(() {
                if (controller.errorMessage.value.isNotEmpty &&
                    controller.allAttractions.isEmpty) {
                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: Column(
                          children: [
                            Text(
                              controller.errorMessage.value.tr,
                              style: AttractionsTextStyles.bodyMd.copyWith(
                                color: AttractionsColors.error,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: controller.loadInitialAttractions,
                              child: Text('home_retry'.tr),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                final nearby = controller.homeNearby;
                if (nearby.isEmpty && !controller.isLoading.value) {
                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 24,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: Text(
                          'home_no_nearby'.tr,
                          style: AttractionsTextStyles.bodyMd.copyWith(
                            color: AttractionsColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverList.separated(
                    itemCount: nearby.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final place = nearby[index];
                      return NearbyAttractionTile(
                        attraction: place,
                        onTap: () => _handleAttractionTap(place),
                      );
                    },
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
