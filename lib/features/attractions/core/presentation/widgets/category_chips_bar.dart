import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class CategoryChipsBar extends StatelessWidget {
  final List<String> categories;
  final String selectedCategory;
  final ValueChanged<String> onSelected;

  const CategoryChipsBar({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onSelected,
  });

  IconData? _iconForCategory(String category) {
    switch (category) {
      case 'History':
        return Icons.account_balance_outlined;
      case 'Museums':
        return Icons.museum_outlined;
      case 'Food':
        return Icons.restaurant_outlined;
      case 'Nature':
        return Icons.park_outlined;
      case 'Religious Sites':
        return Icons.mosque_outlined;
      case 'Shopping':
        return Icons.shopping_bag_outlined;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = category == selectedCategory;
          final icon = _iconForCategory(category);

          return Material(
            color: isSelected
                ? AttractionsColors.primary
                : AttractionsColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              onTap: () => onSelected(category),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: isSelected
                      ? null
                      : Border.all(color: AttractionsColors.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: 16,
                        color: isSelected
                            ? AttractionsColors.onPrimary
                            : AttractionsColors.primary,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      'category_$category'.tr,
                      style: AttractionsTextStyles.labelMd.copyWith(
                        color: isSelected
                            ? AttractionsColors.onPrimary
                            : AttractionsColors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
