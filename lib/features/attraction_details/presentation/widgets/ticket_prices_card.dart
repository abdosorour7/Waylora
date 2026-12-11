import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/data/models/ticket_prices.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Entry prices by audience, add-ons, notes and where the numbers come from.
///
/// Without curated prices it falls back to OpenStreetMap's fee flag, and
/// otherwise says plainly that the price is unknown.
class TicketPricesCard extends StatelessWidget {
  const TicketPricesCard({
    super.key,
    required this.isLoading,
    required this.prices,
    required this.hasEntryFee,
    required this.onOpenSource,
  });

  final bool isLoading;
  final TicketPrices? prices;

  /// OSM fee flag, used only when [prices] is `null`.
  final bool? hasEntryFee;
  final VoidCallback onOpenSource;

  @override
  Widget build(BuildContext context) {
    final curated = prices;

    final Widget child;
    if (isLoading) {
      child = const _LoadingContent();
    } else if (curated == null) {
      child = _FallbackContent(hasEntryFee: hasEntryFee);
    } else if (curated.isFree) {
      child = _FreeContent(prices: curated);
    } else {
      child = _PriceList(prices: curated, onOpenSource: onOpenSource);
    }

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AttractionsColors.outlineVariant),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: AlignmentDirectional.topStart,
        child: child,
      ),
    );
  }
}

class _PriceList extends StatelessWidget {
  const _PriceList({required this.prices, required this.onOpenSource});

  final TicketPrices prices;
  final VoidCallback onOpenSource;

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      for (final group in prices.groups)
        _Section(
          title: group.title.tr,
          rows: [
            for (final tier in group.tiers)
              _PriceRow(
                label: tier.label.tr,
                price: _formatPrice(tier.price, prices.currency),
              ),
          ],
        ),
      if (prices.extras.isNotEmpty)
        _Section(
          title: 'details_add_ons'.tr,
          rows: [
            for (final extra in prices.extras)
              _PriceRow(
                label: extra.label.tr,
                price: _formatPrice(extra.price, prices.currency),
              ),
          ],
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const _Divider(),
          sections[i],
        ],
        if (prices.notes.isNotEmpty) ...[
          const _Divider(),
          _Notes(notes: prices.notes),
        ],
        _SourceFooter(prices: prices, onOpenSource: onOpenSource),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AttractionsTextStyles.labelMd.copyWith(
              color: AttractionsColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          ...rows,
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.label, required this.price});

  final String label;
  final String price;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: AttractionsTextStyles.bodyMd)),
          const SizedBox(width: 12),
          Text(
            price,
            style: AttractionsTextStyles.titleSm.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.notes});

  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        children: [
          for (final note in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AttractionsColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      note.tr,
                      style: AttractionsTextStyles.bodySm.copyWith(
                        color: AttractionsColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "Official prices · Checked Dec 2026" plus a link to the source page.
class _SourceFooter extends StatelessWidget {
  const _SourceFooter({required this.prices, required this.onOpenSource});

  final TicketPrices prices;
  final VoidCallback onOpenSource;

  @override
  Widget build(BuildContext context) {
    final checked = prices.lastVerified;
    final text = [
      if (prices.source != null) 'details_official_prices'.tr,
      if (checked != null)
        'details_checked_date'.trParams({'date': _formatMonth(checked)}),
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
      color: AttractionsColors.surfaceContainerLow,
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                text,
                style: AttractionsTextStyles.bodySm.copyWith(
                  color: AttractionsColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (prices.source != null)
            TextButton.icon(
              onPressed: onOpenSource,
              style: TextButton.styleFrom(
                foregroundColor: AttractionsColors.primary,
                textStyle: AttractionsTextStyles.labelMd,
                visualDensity: VisualDensity.compact,
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: Text('details_source'.tr),
            ),
        ],
      ),
    );
  }
}

class _FreeContent extends StatelessWidget {
  const _FreeContent({required this.prices});

  final TicketPrices prices;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StatusLine(
          icon: Icons.check_circle_rounded,
          color: AttractionsColors.success,
          title: 'details_free_entry'.tr,
        ),
        if (prices.notes.isNotEmpty) ...[
          const _Divider(),
          _Notes(notes: prices.notes),
        ],
      ],
    );
  }
}

class _FallbackContent extends StatelessWidget {
  const _FallbackContent({required this.hasEntryFee});

  final bool? hasEntryFee;

  @override
  Widget build(BuildContext context) {
    return switch (hasEntryFee) {
      false => _StatusLine(
        icon: Icons.check_circle_rounded,
        color: AttractionsColors.success,
        title: 'details_free_entry'.tr,
        subtitle: 'details_osm_based'.tr,
      ),
      true => _StatusLine(
        icon: Icons.confirmation_number_outlined,
        color: AttractionsColors.primary,
        title: 'details_entry_fee_applies'.tr,
        subtitle: 'details_prices_not_listed'.tr,
      ),
      null => _StatusLine(
        icon: Icons.confirmation_number_outlined,
        color: AttractionsColors.onSurfaceVariant,
        title: 'details_prices_unavailable'.tr,
        subtitle: 'details_check_entrance_or_website'.tr,
      ),
    };
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: subtitle == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AttractionsTextStyles.titleSm),
                if (subtitle case final text?) ...[
                  const SizedBox(height: 2),
                  Text(
                    text,
                    style: AttractionsTextStyles.bodyMd.copyWith(
                      color: AttractionsColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingContent extends StatelessWidget {
  const _LoadingContent();

  @override
  Widget build(BuildContext context) {
    Widget row(double labelWidth) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [_bar(labelWidth), _bar(64)],
      ),
    );

    return Semantics(
      label: 'details_loading_prices'.tr,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_bar(80, height: 10), row(90), row(70)],
        ),
      ),
    );
  }

  static Widget _bar(double width, {double height = 12}) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AttractionsColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => const Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: AttractionsColors.outlineVariant,
  );
}

/// 1000 → "EGP 1,000"; 12.5 → "EGP 12.50".
String _formatPrice(double price, String currency) {
  final whole = price.truncate();
  final digits = whole.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => ',',
  );
  final cents = price == whole
      ? ''
      : '.${((price - whole) * 100).round().toString().padLeft(2, '0')}';
  return '$currency $digits$cents';
}

String _formatMonth(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1].tr} ${date.year}';
}
