import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// "3 of 8 visited" with a progress bar.
class VisitProgressCard extends StatelessWidget {
  const VisitProgressCard({
    super.key,
    required this.visitedCount,
    required this.totalCount,
  });

  final int visitedCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final progress = totalCount == 0 ? 0.0 : visitedCount / totalCount;
    final isComplete = totalCount > 0 && visitedCount == totalCount;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AttractionsColors.primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isComplete ? 'Trip complete!'.tr : 'Your progress'.tr,
                  style: AttractionsTextStyles.labelLg.copyWith(
                    color: AttractionsColors.onPrimary.withValues(alpha: 0.85),
                  ),
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: AttractionsTextStyles.titleMd.copyWith(
                  color: AttractionsColors.onPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '@visited of @total visited'.trParams({
              'visited': '$visitedCount',
              'total': '$totalCount',
            }),
            style: AttractionsTextStyles.headlineMd.copyWith(
              color: AttractionsColors.onPrimary,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 6,
                backgroundColor: AttractionsColors.onPrimary.withValues(
                  alpha: 0.25,
                ),
                valueColor: const AlwaysStoppedAnimation(
                  AttractionsColors.accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
