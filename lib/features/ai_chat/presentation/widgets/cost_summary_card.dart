import 'package:get/get.dart';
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
          Text('ai_est_costs'.tr, style: AttractionsTextStyles.titleMd),
          const SizedBox(height: 12),
          _row(
            (trip.travelers == 1 ? 'ai_tickets_one' : 'ai_tickets_many')
                .trParams({'n': '${trip.travelers}'}),
            money(c.tickets),
          ),
          _row('ai_transport_est'.tr, money(c.transport)),
          const Divider(height: 20),
          _row('ai_known_total'.tr, money(c.knownTotal), bold: true),
          _row('ai_per_person'.tr, money(c.perPerson)),
          if (c.unknownCostPlaceIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'ai_not_included'.trParams({
                'names': c.unknownCostPlaceIds.map(nameOf).join(', '),
              }),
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
    (b.scope == 'per_person' ? 'ai_budget_per_person' : 'ai_budget_group')
        .trParams({'amount': formatAmount(b.amount), 'cur': b.currency});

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
      'ai_fits_budget'.trParams({'b': budgetText}),
      ),
      false => (
      Icons.error_rounded,
      AttractionsColors.onErrorContainer,
      AttractionsColors.errorContainer,
      'ai_over_budget'.trParams({'b': budgetText}),
      ),
      null => (
      Icons.help_rounded,
      AttractionsColors.onWarningContainer,
      AttractionsColors.warningContainer,
      c.budgetForGroup == null
          ? 'ai_budget_unchecked'.trParams({
        'costCur': c.currency,
        'budgetCur': b.currency,
      })
          : 'ai_cant_confirm'.trParams({'b': budgetText}),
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
