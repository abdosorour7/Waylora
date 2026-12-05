import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Sticky bottom bar with the screen's primary action.
///
/// Phase 2 adds the "Add to My List" toggle next to Directions.
class DetailsActionBar extends StatelessWidget {
  const DetailsActionBar({super.key, required this.onDirections});

  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: AttractionsColors.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: onDirections,
            style: FilledButton.styleFrom(
              backgroundColor: AttractionsColors.primary,
              foregroundColor: AttractionsColors.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: AttractionsTextStyles.labelLg,
            ),
            icon: const Icon(Icons.directions_rounded, size: 20),
            label: Text('Get directions'.tr),
          ),
        ),
      ),
    );
  }
}
