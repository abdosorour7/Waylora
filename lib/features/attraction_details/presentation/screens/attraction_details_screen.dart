import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attraction_details/presentation/controllers/attraction_details_controller.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_about_section.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_action_bar.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_hero_header.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_location_card.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_section.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_title_section.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/opening_hours_card.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/ticket_prices_card.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class AttractionDetailsScreen extends StatefulWidget {
  const AttractionDetailsScreen({super.key});

  static const double _horizontalPadding = 20;
  static const double _sectionSpacing = 28;

  @override
  State<AttractionDetailsScreen> createState() =>
      _AttractionDetailsScreenState();
}

class _AttractionDetailsScreenState extends State<AttractionDetailsScreen> {
  AttractionDetailsController? _controller;
  String? _controllerTag;
  bool _resolved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolved) return;
    _resolved = true;

    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    if (routeArgs is AttractionDetailsArgs) {
      _controllerTag = routeArgs.tag;
      if (Get.isRegistered<AttractionDetailsController>(tag: routeArgs.tag)) {
        _controller =
            Get.find<AttractionDetailsController>(tag: routeArgs.tag);
      } else {
        _controller = Get.put<AttractionDetailsController>(
          AttractionDetailsController(attraction: routeArgs.attraction),
          tag: routeArgs.tag,
        );
      }
    } else if (routeArgs is AttractionModel) {
      _controller = Get.isRegistered<AttractionDetailsController>()
          ? Get.find<AttractionDetailsController>()
          : Get.put<AttractionDetailsController>(
        AttractionDetailsController(attraction: routeArgs),
      );
    } else if (Get.isRegistered<AttractionDetailsController>()) {
      _controller = Get.find<AttractionDetailsController>();
    }
  }

  @override
  void dispose() {
    final tag = _controllerTag;
    if (tag != null &&
        Get.isRegistered<AttractionDetailsController>(tag: tag)) {
      Get.delete<AttractionDetailsController>(tag: tag, force: true);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final attraction = controller?.attraction;
    if (controller == null || attraction == null) {
      return const _AttractionNotFound();
    }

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
              AttractionDetailsScreen._horizontalPadding,
              20,
              AttractionDetailsScreen._horizontalPadding,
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
                const SizedBox(height: AttractionDetailsScreen._sectionSpacing),
                DetailsSection(
                  title: 'Opening hours'.tr,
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
                const SizedBox(height: AttractionDetailsScreen._sectionSpacing),
                DetailsSection(
                  title: 'Ticket prices'.tr,
                  child: Obx(
                        () => TicketPricesCard(
                      isLoading: controller.isLoadingPrices.value,
                      prices: controller.ticketPrices.value,
                      hasEntryFee: controller.hasEntryFee,
                      onOpenSource: controller.openPriceSource,
                    ),
                  ),
                ),
                const SizedBox(height: AttractionDetailsScreen._sectionSpacing),
                DetailsSection(
                  title: 'About'.tr,
                  child: Obx(
                        () => DetailsAboutSection(
                      description: attraction.description,
                      isExpanded: controller.isDescriptionExpanded.value,
                      onToggle: controller.toggleDescription,
                    ),
                  ),
                ),
                const SizedBox(height: AttractionDetailsScreen._sectionSpacing),
                DetailsSection(
                  title: 'Location'.tr,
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
                'Attraction not found'.tr,
                style: AttractionsTextStyles.titleMd,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Go back and pick a place to see its details.'.tr,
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
                child: Text('Go back'.tr),
              ),
            ],
          ),
        ),
      ),
    );
  }
}