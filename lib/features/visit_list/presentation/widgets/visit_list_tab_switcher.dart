import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';

/// Segmented control: "To visit (n)" | "Visited (n)".
///
/// One thumb slides between the segments (no cross-fading boxes), and the
/// counts pop when they change so moving a place between tabs is visible.
class VisitListTabSwitcher extends StatelessWidget {
  const VisitListTabSwitcher({
    super.key,
    required this.selected,
    required this.toVisitCount,
    required this.visitedCount,
    required this.onChanged,
  });

  final VisitListTab selected;
  final int toVisitCount;
  final int visitedCount;
  final ValueChanged<VisitListTab> onChanged;

  static const double _height = 40;
  static const double _inset = 3;
  static const Duration _duration = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final isVisitedTab = selected == VisitListTab.visited;

    return Container(
      height: _height,
      padding: const EdgeInsets.all(_inset),
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: _duration,
            curve: Curves.easeOutCubic,
            alignment: isVisitedTab
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AttractionsColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x12000000),
                      blurRadius: 6,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                _Segment(
                  label: 'list_tab_to_visit'.tr,
                  count: toVisitCount,
                  isSelected: !isVisitedTab,
                  onTap: () => _select(VisitListTab.toVisit),
                ),
                _Segment(
                  label: 'list_tab_visited'.tr,
                  count: visitedCount,
                  isSelected: isVisitedTab,
                  onTap: () => _select(VisitListTab.visited),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _select(VisitListTab tab) {
    if (tab == selected) return;
    HapticFeedback.selectionClick();
    onChanged(tab);
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedDefaultTextStyle(
                duration: VisitListTabSwitcher._duration,
                style: AttractionsTextStyles.labelMd.copyWith(
                  color: isSelected
                      ? AttractionsColors.onSurface
                      : AttractionsColors.onSurfaceVariant,
                ),
                child: Text(label),
              ),
              const SizedBox(width: 6),
              _CountBadge(count: count, isSelected: isSelected),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.isSelected});

  final int count;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: VisitListTabSwitcher._duration,
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: isSelected
            ? AttractionsColors.primaryContainer
            : AttractionsColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: Text(
          '$count',
          key: ValueKey(count),
          textAlign: TextAlign.center,
          style: AttractionsTextStyles.labelSm.copyWith(
            color: isSelected
                ? AttractionsColors.primary
                : AttractionsColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
