import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:waylora/features/ai_chat/data/models/trip_preferences.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// What the assistant knows (filled chips) and still needs (outlined chips).
class PreferenceChips extends StatelessWidget {
  const PreferenceChips({
    super.key,
    required this.preferences,
    required this.missingFields,
  });

  final TripPreferences preferences;
  final List<String> missingFields;

  @override
  Widget build(BuildContext context) {
    final known = preferences.labels;
    final missing = [
      for (final f in missingFields)
        'ai_missing_$f'.tr != 'ai_missing_$f'
            ? 'ai_missing_$f'.tr
            : (missingFieldLabels[f] ?? f),
    ];
    if (known.isEmpty && missing.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          for (final label in known) _chip(label, filled: true),
          for (final label in missing) _chip(label, filled: false),
        ],
      ),
    );
  }

  Widget _chip(String label, {required bool filled}) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: filled ? AttractionsColors.primaryContainer : null,
          border: filled ? null : Border.all(color: AttractionsColors.outline),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              filled ? Icons.check_rounded : Icons.help_outline_rounded,
              size: 14,
              color: filled
                  ? AttractionsColors.onPrimaryContainer
                  : AttractionsColors.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: AttractionsTextStyles.labelSm.copyWith(
                color: filled
                    ? AttractionsColors.onPrimaryContainer
                    : AttractionsColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
