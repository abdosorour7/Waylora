import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/presentation/controllers/attraction_details_controller.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_about_section.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_action_bar.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_hero_header.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_location_card.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_section.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_title_section.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/opening_hours_card.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/ticket_prices_card.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class AttractionDetailsScreen extends GetView<AttractionDetailsController> {
  const AttractionDetailsScreen({super.key});

  static const double _horizontalPadding = 20;
  static const double _sectionSpacing = 28;

  @override
  Widget build(BuildContext context) {
    final attraction = controller.attraction;
    if (attraction == null) return const _AttractionNotFound();

    return Scaffold(
      backgroundColor: AttractionsColors.surface,
      bottomNavigationBar: Obx(
            () => DetailsActionBar(
          isSaved: controller.isSaved,
          onToggleSaved: controller.toggleSaved,
          onDirections: controller.openDirections,
        ),
      ),
      body: CustomScrollView(
        slivers: [
          DetailsHeroHeader(
            attraction: attraction,
            onShare: controller.shareAttraction,
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              _horizontalPadding,
              20,
              _horizontalPadding,
              32,
            ),
            sliver: SliverList.list(
              children: [
                Obx(
                      () => DetailsTitleSection(
                    attraction: attraction,
                    isOpenNow: controller.isOpenNow,
                  ),
                ),
                const SizedBox(height: _sectionSpacing),
                DetailsSection(
                  title: 'details_section_hours'.tr,
                  child: Obx(
                        () => OpeningHoursCard(
                      status: controller.detailsStatus.value,
                      hours: controller.openingHours,
                      rawHours: controller.details.value?.rawOpeningHours,
                      now: controller.now.value,
                      onRetry: controller.loadDetails,
                    ),
                  ),
                ),
                const SizedBox(height: _sectionSpacing),
                DetailsSection(
                  title: 'details_section_prices'.tr,
                  child: Obx(
                        () => TicketPricesCard(
                      isLoading: controller.isLoadingPrices.value,
                      prices: controller.ticketPrices.value,
                      hasEntryFee: controller.hasEntryFee,
                      onOpenSource: controller.openPriceSource,
                    ),
                  ),
                ),
                const SizedBox(height: _sectionSpacing),
                DetailsSection(
                  title: 'details_section_about'.tr,
                  child: Obx(
                        () => DetailsAboutSection(
                      description: attraction.description,
                      isExpanded: controller.isDescriptionExpanded.value,
                      onToggle: controller.toggleDescription,
                    ),
                  ),
                ),
                const SizedBox(height: _sectionSpacing),
                DetailsSection(
                  title: 'details_section_location'.tr,
                  child: Obx(
                        () => DetailsLocationCard(
                      attraction: attraction,
                      onCopyAddress: controller.copyAddress,
                      phone: controller.phone,
                      website: controller.website,
                      onCall: controller.callPhone,
                      onOpenWebsite: controller.openWebsite,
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

/// Shown if the route is opened without an attraction argument.
class _AttractionNotFound extends StatelessWidget {
  const _AttractionNotFound();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AttractionsColors.surface,
      appBar: AppBar(backgroundColor: AttractionsColors.surface, elevation: 0),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.travel_explore_rounded,
                size: 56,
                color: AttractionsColors.outline,
              ),
              const SizedBox(height: 16),
              Text(
                'details_not_found_title'.tr,
                style: AttractionsTextStyles.titleMd,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'details_not_found_body'.tr,
                style: AttractionsTextStyles.bodyMd.copyWith(
                  color: AttractionsColors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: Get.back,
                style: FilledButton.styleFrom(
                  backgroundColor: AttractionsColors.primary,
                ),
                child: Text('details_go_back'.tr),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
