import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Address (with copy), distance, and the place's phone and website when the
/// details provide them. Contact rows are tappable: call or open the site.
class DetailsLocationCard extends StatelessWidget {
  const DetailsLocationCard({
    super.key,
    required this.attraction,
    required this.onCopyAddress,
    this.phone,
    this.website,
    this.onCall,
    this.onOpenWebsite,
  });

  final AttractionModel attraction;
  final VoidCallback onCopyAddress;
  final String? phone;
  final String? website;
  final VoidCallback? onCall;
  final VoidCallback? onOpenWebsite;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      _InfoRow(
        icon: Icons.location_on_outlined,
        title: 'details_address'.tr,
        value: attraction.address,
        trailing: IconButton(
          tooltip: 'details_copy_address'.tr,
          onPressed: onCopyAddress,
          icon: const Icon(
            Icons.copy_rounded,
            size: 20,
            color: AttractionsColors.primary,
          ),
        ),
      ),
      _InfoRow(
        icon: Icons.near_me_outlined,
        title: 'details_distance'.tr,
        value: 'details_distance_from_you'.trParams({
          'distance': attraction.formattedDistance,
        }),
      ),
      if (phone case final number?)
        _InfoRow(
          icon: Icons.call_outlined,
          title: 'details_phone'.tr,
          // Phone numbers read left-to-right in every locale.
          value: number,
          valueDirection: TextDirection.ltr,
          onTap: onCall,
          trailing: _TrailingIcon(Icons.call_rounded, tooltip: 'details_call'.tr),
        ),
      if (website case final url?)
        _InfoRow(
          icon: Icons.language_rounded,
          title: 'details_website'.tr,
          value: displayHost(url),
          valueDirection: TextDirection.ltr,
          onTap: onOpenWebsite,
          trailing: _TrailingIcon(
            Icons.open_in_new_rounded,
            tooltip: 'details_open_website'.tr,
          ),
        ),
    ];

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AttractionsColors.outlineVariant),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: AttractionsColors.outlineVariant,
                ),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }

  /// `https://www.egymonuments.gov.eg/en/museums` → `egymonuments.gov.eg`.
  static String displayHost(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    if (host.isEmpty) return url;
    return host.startsWith('www.') ? host.substring(4) : host;
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    required this.value,
    this.valueDirection,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final TextDirection? valueDirection;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        16,
        12,
        trailing == null ? 16 : 4,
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
                Text(
                  value,
                  textDirection: valueDirection,
                  style: AttractionsTextStyles.bodyMd,
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );

    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// Matches the size of an [IconButton] so rows line up; the row is the tap
/// target.
class _TrailingIcon extends StatelessWidget {
  const _TrailingIcon(this.icon, {required this.tooltip});

  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox.square(
        dimension: 48,
        child: Icon(icon, size: 20, color: AttractionsColors.primary),
      ),
    );
  }
}
