import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Sticky bottom bar: Save to My List (secondary) + Get directions (primary).
class DetailsActionBar extends StatelessWidget {
  const DetailsActionBar({
    super.key,
    required this.isSaved,
    required this.onToggleSaved,
    required this.onDirections,
  });

  final bool isSaved;
  final VoidCallback onToggleSaved;
  final VoidCallback onDirections;

  static const double _buttonHeight = 52;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );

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
        child: Row(
          children: [
            _SaveButton(
              isSaved: isSaved,
              onPressed: onToggleSaved,
              height: _buttonHeight,
              shape: shape,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: _buttonHeight,
                child: FilledButton.icon(
                  onPressed: onDirections,
                  style: FilledButton.styleFrom(
                    backgroundColor: AttractionsColors.primary,
                    foregroundColor: AttractionsColors.onPrimary,
                    shape: shape,
                    textStyle: AttractionsTextStyles.labelLg,
                  ),
                  icon: const Icon(Icons.directions_rounded, size: 20),
                  label: Text('details_get_directions'.tr),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({
    required this.isSaved,
    required this.onPressed,
    required this.height,
    required this.shape,
  });

  final bool isSaved;
  final VoidCallback onPressed;
  final double height;
  final OutlinedBorder shape;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: isSaved,
      child: SizedBox(
        height: height,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: isSaved
                ? AttractionsColors.primaryContainer
                : AttractionsColors.surfaceContainerLowest,
            foregroundColor: AttractionsColors.primary,
            side: BorderSide(
              color: isSaved
                  ? AttractionsColors.primaryContainer
                  : AttractionsColors.outline,
            ),
            shape: shape,
            // The app theme makes outlined buttons full-width; inside a Row
            // that is unbounded, so size this one to its content instead.
            minimumSize: Size(0, height),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            textStyle: AttractionsTextStyles.labelLg,
          ),
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              key: ValueKey(isSaved),
              size: 20,
            ),
          ),
          label: Text(isSaved ? 'details_saved'.tr : 'save'.tr),
        ),
      ),
    );
  }
}
