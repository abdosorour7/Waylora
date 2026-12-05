import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Full address with a copy action, plus distance from the user.
class DetailsLocationCard extends StatelessWidget {
  const DetailsLocationCard({
    super.key,
    required this.attraction,
    required this.onCopyAddress,
  });

  final AttractionModel attraction;
  final VoidCallback onCopyAddress;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AttractionsColors.outlineVariant),
      ),
      child: Column(
        children: [
          _LocationRow(
            icon: Icons.location_on_outlined,
            title: 'Address'.tr,
            value: attraction.address,
            action: IconButton(
              tooltip: 'Copy address'.tr,
              onPressed: onCopyAddress,
              icon: const Icon(
                Icons.copy_rounded,
                size: 20,
                color: AttractionsColors.primary,
              ),
            ),
          ),
          const Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: AttractionsColors.outlineVariant,
          ),
          _LocationRow(
            icon: Icons.near_me_outlined,
            title: 'Distance'.tr,
            value: '${attraction.formattedDistance} ${'from you'.tr}',
          ),
        ],
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.icon,
    required this.title,
    required this.value,
    this.action,
  });

  final IconData icon;
  final String title;
  final String value;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        16,
        12,
        action == null ? 16 : 4,
        12,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AttractionsColors.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: AttractionsColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AttractionsTextStyles.bodySm),
                const SizedBox(height: 2),
                Text(value, style: AttractionsTextStyles.bodyMd),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
