import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Name, short address and the key facts (rating, distance, status, setting).
class DetailsTitleSection extends StatelessWidget {
  const DetailsTitleSection({
    super.key,
    required this.attraction,
    required this.isOpenNow,
  });

  final AttractionModel attraction;

  /// Live status from the opening hours when known.
  final bool isOpenNow;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(attraction.name, style: AttractionsTextStyles.headlineLg),
        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 16,
              color: AttractionsColors.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                attraction.address,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AttractionsTextStyles.bodyMd.copyWith(
                  color: AttractionsColors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FactChip(
              icon: Icons.star_rounded,
              iconColor: AttractionsColors.accent,
              label: attraction.rating.toStringAsFixed(1),
              trailing: attraction.reviewCount > 0
                  ? '(${_formatCount(attraction.reviewCount)})'
                  : null,
            ),
            _FactChip(
              icon: Icons.near_me_outlined,
              label: 'details_distance_away'.trParams({
                'distance': attraction.formattedDistance,
              }),
            ),
            _StatusChip(isOpen: isOpenNow),
            _FactChip(
              icon: attraction.isIndoor
                  ? Icons.roofing_outlined
                  : Icons.wb_sunny_outlined,
              label: attraction.isIndoor ? 'details_indoor'.tr : 'details_outdoor'.tr,
            ),
          ],
        ),
      ],
    );
  }

  /// 950 → "950", 2418 → "2.4k", 12000 → "12k".
  static String _formatCount(int count) {
    if (count < 1000) return '$count';
    final text = (count / 1000).toStringAsFixed(1);
    return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}k';
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip({
    required this.icon,
    required this.label,
    this.iconColor = AttractionsColors.onSurfaceVariant,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return _ChipShell(
      background: AttractionsColors.surfaceContainerLowest,
      border: AttractionsColors.outlineVariant,
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 6),
        Text(label, style: AttractionsTextStyles.labelMd),
        if (trailing != null) ...[
          const SizedBox(width: 4),
          Text(trailing!, style: AttractionsTextStyles.bodySm),
        ],
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.isOpen});

  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final foreground = isOpen
        ? AttractionsColors.onSuccessContainer
        : AttractionsColors.onErrorContainer;

    return _ChipShell(
      background: isOpen
          ? AttractionsColors.successContainer
          : AttractionsColors.errorContainer,
      border: Colors.transparent,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: isOpen ? AttractionsColors.success : AttractionsColors.error,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          isOpen ? 'details_open_now'.tr : 'details_closed'.tr,
          style: AttractionsTextStyles.labelMd.copyWith(color: foreground),
        ),
      ],
    );
  }
}

class _ChipShell extends StatelessWidget {
  const _ChipShell({
    required this.background,
    required this.border,
    required this.children,
  });

  final Color background;
  final Color border;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}
