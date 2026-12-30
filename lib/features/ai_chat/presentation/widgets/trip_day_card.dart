import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/data/models/trip_preferences.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// One day of the itinerary as a timeline of stops.
class TripDayCard extends StatelessWidget {
  const TripDayCard({
    super.key,
    required this.day,
    required this.nameOf,
    required this.onOpenPlace,
    required this.isInVisitList,
    required this.onAddToVisitList,
    this.highlighted = false,
  });

  final TripDay day;
  final String Function(String placeId) nameOf;
  final ValueChanged<String> onOpenPlace;
  final bool Function(String placeId) isInVisitList;
  final ValueChanged<String> onAddToVisitList;

  /// Set when the last edit changed this day.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted
              ? AttractionsColors.primary
              : AttractionsColors.outlineVariant,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('ai_day'.trParams({'n': '${day.day}'}), style: AttractionsTextStyles.titleMd),
              if (highlighted) ...[
                const SizedBox(width: 8),
                Text(
                  'ai_updated'.tr,
                  style: AttractionsTextStyles.labelSm.copyWith(
                    color: AttractionsColors.primary,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: day.transportCost > 0
                    ? Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Text(
                    '~${formatAmount(day.transportCost)} EGP transport',
                    textAlign: TextAlign.end,
                    style: AttractionsTextStyles.labelSm.copyWith(
                      color: AttractionsColors.onSurfaceVariant,
                    ),
                  ),
                )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final activity in day.activities) ...[
            if (activity.travelMinutes > 0) _TravelLine(activity: activity),
            _ActivityTile(
              activity: activity,
              name: nameOf(activity.placeId),
              onOpen: () => onOpenPlace(activity.placeId),
              inVisitList: isInVisitList(activity.placeId),
              onAdd: () => onAddToVisitList(activity.placeId),
            ),
          ],
        ],
      ),
    );
  }
}

class _TravelLine extends StatelessWidget {
  const _TravelLine({required this.activity});

  final TripActivity activity;

  @override
  Widget build(BuildContext context) {
    final walk = activity.travelMode == 'walk';
    final km = activity.distanceKm;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 18, top: 2, bottom: 2),
      child: Row(
        children: [
          Icon(
            walk ? Icons.directions_walk_rounded : Icons.local_taxi_rounded,
            size: 16,
            color: AttractionsColors.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${(walk ? 'ai_travel_walk' : 'ai_travel_car').trParams({'m': '${activity.travelMinutes}'})}'
                  '${km == null ? '' : ' · ${'ai_km_straight'.trParams({'k': km.toStringAsFixed(1)})}'}',
              style: AttractionsTextStyles.labelSm.copyWith(
                color: AttractionsColors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.activity,
    required this.name,
    required this.onOpen,
    required this.inVisitList,
    required this.onAdd,
  });

  final TripActivity activity;
  final String name;
  final VoidCallback onOpen;
  final bool inVisitList;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 48,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity.startTime,
                    style: AttractionsTextStyles.labelLg,
                  ),
                  Text(
                    activity.endTime,
                    style: AttractionsTextStyles.labelSm.copyWith(
                      color: AttractionsColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: AttractionsTextStyles.titleSm),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _costText(activity),
                        style: AttractionsTextStyles.bodySm.copyWith(
                          color: AttractionsColors.onSurfaceVariant,
                        ),
                      ),
                      VerificationBadge(status: activity.verificationStatus),
                    ],
                  ),
                  if (activity.note != null && activity.note!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    // Arabic notes need RTL, or their full stop jumps sides.
                    Text(
                      activity.note!,
                      textDirection:
                          RegExp(r'[\u0600-\u06FF]').hasMatch(activity.note!)
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                      style: AttractionsTextStyles.bodySm,
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: inVisitList ? 'ai_in_my_list'.tr : 'ai_add_to_my_list'.tr,
              onPressed: inVisitList ? null : onAdd,
              icon: Icon(
                inVisitList
                    ? Icons.bookmark_added_rounded
                    : Icons.bookmark_add_outlined,
                color: inVisitList
                    ? AttractionsColors.primary
                    : AttractionsColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _costText(TripActivity a) {
    final cost = a.estimatedCost;
    if (cost == null) return 'ai_price_unknown'.tr;
    if (cost == 0) return 'ai_free_entry'.tr;
    return 'ai_tickets_cost'.trParams({
      'amount': formatAmount(cost),
      'cur': a.currency,
    });
  }
}

/// Makes it explicit whether a price is confirmed, estimated or unknown.
class VerificationBadge extends StatelessWidget {
  const VerificationBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (String label, Color fg, Color bg) = switch (status) {
      'verified' => (
      'ai_verified'.tr,
      AttractionsColors.onSuccessContainer,
      AttractionsColors.successContainer,
      ),
      'estimated' => (
      'ai_estimate'.tr,
      AttractionsColors.onWarningContainer,
      AttractionsColors.warningContainer,
      ),
      _ => (
      'ai_unconfirmed'.tr,
      AttractionsColors.onSurfaceVariant,
      AttractionsColors.surfaceContainerHigh,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: AttractionsTextStyles.labelSm.copyWith(color: fg),
      ),
    );
  }
}
