import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';

/// "3 places" on the start side, the current order with a sort menu on the
/// end side.
class VisitListSortBar extends StatelessWidget {
  const VisitListSortBar({
    super.key,
    required this.count,
    required this.tab,
    required this.sort,
    required this.onChanged,
  });

  final int count;
  final VisitListTab tab;
  final VisitListSort sort;
  final ValueChanged<VisitListSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            count == 1
                ? 'list_place_one'.tr
                : 'list_places'.trParams({'count': '$count'}),
            style: AttractionsTextStyles.bodySm,
          ),
        ),
        PopupMenuButton<VisitListSort>(
          tooltip: 'list_sort'.tr,
          initialValue: sort,
          position: PopupMenuPosition.under,
          color: AttractionsColors.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          onOpened: HapticFeedback.selectionClick,
          onSelected: onChanged,
          itemBuilder: (context) => [
            for (final option in VisitListSort.values)
              PopupMenuItem(
                value: option,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        labelFor(option, tab),
                        style: AttractionsTextStyles.bodyMd.copyWith(
                          color: option == sort
                              ? AttractionsColors.primary
                              : AttractionsColors.onSurface,
                        ),
                      ),
                    ),
                    if (option == sort)
                      const Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: AttractionsColors.primary,
                      ),
                  ],
                ),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.sort_rounded,
                  size: 18,
                  color: AttractionsColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  labelFor(sort, tab),
                  style: AttractionsTextStyles.labelMd.copyWith(
                    color: AttractionsColors.primary,
                  ),
                ),
                const Icon(
                  Icons.arrow_drop_down_rounded,
                  size: 20,
                  color: AttractionsColors.primary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String labelFor(VisitListSort sort, VisitListTab tab) {
    return switch (sort) {
      VisitListSort.recent =>
      tab == VisitListTab.visited
          ? 'list_sort_recently_visited'.tr
          : 'list_sort_recently_added'.tr,
      VisitListSort.name => 'list_sort_name'.tr,
      VisitListSort.nearest => 'list_sort_nearest'.tr,
      VisitListSort.topRated => 'list_sort_top_rated'.tr,
    };
  }
}
