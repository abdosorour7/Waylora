import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class WayloraBottomNav extends StatelessWidget {
  static const int homeIndex = 0;
  static const int mapIndex = 1;
  static const int myListIndex = 2;
  static const int aiChatIndex = 3;
  static const int profileIndex = 4;
  final int currentIndex;
  final ValueChanged<int>? onTap;

  const WayloraBottomNav({super.key, this.currentIndex = 0, this.onTap});

  static const _items = [
    (icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'nav_home'),
    (icon: Icons.map_outlined, activeIcon: Icons.map_rounded, label: 'nav_map'),
    (
    icon: Icons.checklist_outlined,
    activeIcon: Icons.checklist_rounded,
    label: 'nav_my_list',
    ),
    (
    icon: Icons.auto_awesome_outlined,
    activeIcon: Icons.auto_awesome_rounded,
    label: 'nav_ai_chatpot',
    ),
    (
    icon: Icons.person_outline,
    activeIcon: Icons.person_rounded,
    label: 'nav_profile',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: AttractionsColors.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              final isActive = index == currentIndex;

              return InkWell(
                onTap: () => onTap?.call(index),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AttractionsColors.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Icon(
                          isActive ? item.activeIcon : item.icon,
                          size: 20,
                          color: isActive
                              ? AttractionsColors.onPrimaryContainer
                              : AttractionsColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.label.tr,
                        style: AttractionsTextStyles.labelSm.copyWith(
                          color: isActive
                              ? AttractionsColors.primary
                              : AttractionsColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
