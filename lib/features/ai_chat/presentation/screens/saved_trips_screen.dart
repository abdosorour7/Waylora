import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/data/models/trip_preferences.dart';
import 'package:waylora/features/ai_chat/presentation/ai_chat_routes.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Trips the user saved on this device.
class SavedTripsScreen extends GetView<AiChatController> {
  const SavedTripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AttractionsColors.surface,
      appBar: AppBar(
        backgroundColor: AttractionsColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('ai_saved_trips'.tr, style: AttractionsTextStyles.headlineMd),
      ),
      body: Obx(() {
        final trips = controller.savedTrips.toList();
        if (trips.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'ai_no_saved'.tr,
                textAlign: TextAlign.center,
                style: AttractionsTextStyles.bodyMd.copyWith(
                  color: AttractionsColors.onSurfaceVariant,
                ),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: trips.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final trip = trips[index];
            final names = trip.placeIds
                .map(controller.places.nameOf)
                .join(' · ');
            return Dismissible(
              key: ValueKey('${trip.id}-${trip.version}'),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: AlignmentDirectional.centerEnd,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: AttractionsColors.errorContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: AttractionsColors.onErrorContainer,
                ),
              ),
              onDismissed: (_) => controller.deleteSavedTrip(trip.id),
              child: Material(
                color: AttractionsColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(
                      color: AttractionsColors.outlineVariant,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    '${'ai_day_trip'.trParams({'n': '${trip.durationDays}'})} · '
                        '${(trip.travelers == 1 ? 'ai_traveler_one' : 'ai_traveler_many').trParams({'n': '${trip.travelers}'})}',
                    style: AttractionsTextStyles.titleSm,
                  ),
                  subtitle: Text(
                    '$names\n${'ai_known_costs'.trParams({
                      'amount': formatAmount(trip.costSummary.knownTotal),
                      'cur': trip.costSummary.currency,
                    })}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AttractionsTextStyles.bodySm,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => AiChatRoutes.openTrip(trip, isDraft: false),
                ),
              ),
            );
          },
        );
      }),
    );
  }
}
