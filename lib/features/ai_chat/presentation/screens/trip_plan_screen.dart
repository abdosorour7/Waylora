import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/cost_summary_card.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/trip_day_card.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Route arguments for [TripPlanScreen].
class TripPlanArgs {
  const TripPlanArgs({
    required this.trip,
    this.isDraft = true,
    this.changedDays = const [],
  });

  final TripPlan trip;

  /// A draft from the conversation (can be saved) vs. an already saved trip.
  final bool isDraft;
  final List<int> changedDays;
}

class TripPlanScreen extends GetView<AiChatController> {
  const TripPlanScreen({super.key, this.args, this.onOpenPlace});

  /// Defaults to `Get.arguments`.
  final TripPlanArgs? args;

  /// Opens attraction details for a place id.
  final ValueChanged<String>? onOpenPlace;

  @override
  Widget build(BuildContext context) {
    final arguments = args ?? Get.arguments;
    if (arguments is! TripPlanArgs) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This trip is no longer available.')),
      );
    }
    final trip = arguments.trip;
    final names = controller.places.nameOf;

    return Scaffold(
      backgroundColor: AttractionsColors.surface,
      appBar: AppBar(
        backgroundColor: AttractionsColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '${trip.durationDays}-day trip',
          style: AttractionsTextStyles.headlineMd,
        ),
      ),
      bottomNavigationBar: _ActionBar(trip: trip, isDraft: arguments.isDraft),
      body: Obx(() {
        // Read inside Obx so adding a place to My List updates the icons.
        final inVisitList = {
          for (final id in trip.placeIds)
            if (controller.isPlaceInVisitList(id)) id,
        };
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _Header(trip: trip),
            const SizedBox(height: 16),
            CostSummaryCard(trip: trip, nameOf: names),
            const SizedBox(height: 16),
            for (final day in trip.days) ...[
              TripDayCard(
                day: day,
                nameOf: names,
                highlighted: arguments.changedDays.contains(day.day),
                onOpenPlace: (id) => onOpenPlace?.call(id),
                isInVisitList: inVisitList.contains,
                onAddToVisitList: controller.addPlaceToVisitList,
              ),
              const SizedBox(height: 12),
            ],
            _Assumptions(trip: trip),
          ],
        );
      }),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.trip});

  final TripPlan trip;

  @override
  Widget build(BuildContext context) {
    final city =
        trip.destination[0].toUpperCase() + trip.destination.substring(1);
    final details = [
      city,
      if (trip.startDate != null) 'from ${trip.startDate}',
      '${trip.travelers} ${trip.travelers == 1 ? 'traveler' : 'travelers'}',
      trip.visitorType == 'foreigner' ? 'foreigner prices' : 'Egyptian prices',
    ];
    return Text(
      details.join(' · '),
      style: AttractionsTextStyles.bodyMd.copyWith(
        color: AttractionsColors.onSurfaceVariant,
      ),
    );
  }
}

class _Assumptions extends StatelessWidget {
  const _Assumptions({required this.trip});

  final TripPlan trip;

  @override
  Widget build(BuildContext context) {
    final sources = trip.sources.where((s) => s.url != null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Good to know', style: AttractionsTextStyles.titleMd),
        const SizedBox(height: 8),
        for (final a in trip.assumptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  '),
                Expanded(child: Text(a, style: AttractionsTextStyles.bodySm)),
              ],
            ),
          ),
        if (sources.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Price sources: ${sources.map((s) => s.url).join(', ')}',
            style: AttractionsTextStyles.bodySm.copyWith(
              color: AttractionsColors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _ActionBar extends GetView<AiChatController> {
  const _ActionBar({required this.trip, required this.isDraft});

  final TripPlan trip;
  final bool isDraft;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('add-trip-to-list'),
                onPressed: () => controller.addTripToVisitList(trip),
                icon: const Icon(Icons.playlist_add_rounded),
                label: const Text('Add all to My List'),
              ),
            ),
            if (isDraft) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Obx(() {
                  final saved = controller.isTripSaved(trip);
                  return FilledButton.icon(
                    key: const Key('save-trip'),
                    onPressed: saved ? null : () => controller.saveTrip(trip),
                    icon: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                    ),
                    label: Text(saved ? 'Saved' : 'Save trip'),
                  );
                }),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
