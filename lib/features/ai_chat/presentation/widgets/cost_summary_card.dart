import 'package:flutter/material.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/data/models/trip_preferences.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Costs computed by the server, with an honest budget verdict.
class CostSummaryCard extends StatelessWidget {
  const CostSummaryCard({super.key, required this.trip, required this.nameOf});

  final TripPlan trip;
  final String Function(String placeId) nameOf;

  @override
  Widget build(BuildContext context) {
    final c = trip.costSummary;
    String money(num v) => '${formatAmount(v)} ${c.currency}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AttractionsColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Estimated costs', style: AttractionsTextStyles.titleMd),
          const SizedBox(height: 12),
          _row(
            'Tickets (${trip.travelers} ${trip.travelers == 1 ? 'person' : 'people'})',
            money(c.tickets),
          ),
          _row('Transport between stops (estimate)', money(c.transport)),
          const Divider(height: 20),
          _row('Known total', money(c.knownTotal), bold: true),
          _row('Per person', money(c.perPerson)),
          if (c.unknownCostPlaceIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Not included (price unknown): '
              '${c.unknownCostPlaceIds.map(nameOf).join(', ')}',
              style: AttractionsTextStyles.bodySm.copyWith(
                color: AttractionsColors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          _BudgetVerdict(trip: trip),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    final style = bold
        ? AttractionsTextStyles.labelLg
        : AttractionsTextStyles.bodyMd;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _BudgetVerdict extends StatelessWidget {
  const _BudgetVerdict({required this.trip});

  final TripPlan trip;

  @override
  Widget build(BuildContext context) {
    final c = trip.costSummary;
    final b = trip.budget;
    final budgetText =
        '${formatAmount(b.amount)} ${b.currency} ${b.scope == 'per_person' ? 'per person' : 'for the group'}';

    final (
      IconData icon,
      Color fg,
      Color bg,
      String text,
    ) = switch (c.fitsBudget) {
      true => (
        Icons.check_circle_rounded,
        AttractionsColors.onSuccessContainer,
        AttractionsColors.successContainer,
        'Fits your budget of $budgetText.',
      ),
      false => (
        Icons.error_rounded,
        AttractionsColors.onErrorContainer,
        AttractionsColors.errorContainer,
        'Over your budget of $budgetText.',
      ),
      null => (
        Icons.help_rounded,
        AttractionsColors.onWarningContainer,
        AttractionsColors.warningContainer,
        c.budgetForGroup == null
            ? 'Budget not checked: costs are in ${c.currency}, your budget is in ${b.currency}.'
            : "Can't confirm it fits $budgetText until the unknown prices are known.",
      ),
    };

    return Container(
      key: const Key('budget-verdict'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AttractionsTextStyles.bodySm.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
