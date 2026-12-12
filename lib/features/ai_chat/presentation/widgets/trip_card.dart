import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/data/models/trip_preferences.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Compact summary of a trip, shown under the assistant's reply.
class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.trip,
    required this.onOpen,
    this.changedDays = const [],
    this.isOutdated = false,
  });

  final TripPlan trip;
  final VoidCallback onOpen;
  final List<int> changedDays;

  /// A later message changed this trip; the card opens the latest version.
  final bool isOutdated;

  @override
  Widget build(BuildContext context) {
    final stops = trip.placeIds.length;
    final cost = trip.costSummary;
    return Material(
      color: AttractionsColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('trip-card'),
        onTap: onOpen,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AttractionsColors.primary, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.route_rounded,
                    color: AttractionsColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${'ai_day_trip'.trParams({'n': '${trip.durationDays}'})} · ${_capitalize(trip.destination)}',
                      style: AttractionsTextStyles.titleSm,
                    ),
                  ),
                  Text(
                    'v${trip.version}',
                    style: AttractionsTextStyles.labelSm.copyWith(
                      color: AttractionsColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${(stops == 1 ? 'ai_stop_one' : 'ai_stop_many').trParams({'n': '$stops'})} · '
                    '${'ai_known_costs'.trParams({'amount': formatAmount(cost.knownTotal), 'cur': cost.currency})}'
                    '${cost.unknownCostPlaceIds.isEmpty ? '' : ' ${'ai_plus_unknown'.tr}'}',
                style: AttractionsTextStyles.bodySm.copyWith(
                  color: AttractionsColors.onSurfaceVariant,
                ),
              ),
              if (changedDays.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'ai_changed_days'.trParams({'d': changedDays.join(', ')}),
                  style: AttractionsTextStyles.labelSm.copyWith(
                    color: AttractionsColors.primary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      isOutdated ? 'ai_updated_later'.tr : 'ai_view_plan'.tr,
                      style: AttractionsTextStyles.labelMd.copyWith(
                        color: AttractionsColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: AttractionsColors.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
