import 'package:cached_network_image/cached_network_image.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/attraction_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Collapsing image header. Shows the attraction photo when expanded and a
/// compact title bar when collapsed.
class DetailsHeroHeader extends StatelessWidget {
  const DetailsHeroHeader({
    super.key,
    required this.attraction,
    required this.onShare,
  });

  final AttractionModel attraction;
  final VoidCallback onShare;

  static const double _expandedHeight = 320;

  @override
  Widget build(BuildContext context) {
    final normalized = attraction.withNormalizedCategory();
    final topPadding = MediaQuery.paddingOf(context).top;
    final collapsedHeight = kToolbarHeight + topPadding;

    return SliverAppBar(
      expandedHeight: _expandedHeight,
      pinned: true,
      stretch: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      backgroundColor: AttractionsColors.surface,
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          // 0 = fully expanded, 1 = fully collapsed.
          final range = _expandedHeight + topPadding - collapsedHeight;
          final collapseT =
          (1 - (constraints.maxHeight - collapsedHeight) / range).clamp(
            0.0,
            1.0,
          );
          final isCollapsed = collapseT > 0.85;

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: isCollapsed
                ? SystemUiOverlayStyle.dark
                : SystemUiOverlayStyle.light,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _HeroImage(attraction: normalized),
                const _ScrimGradient(),
                // Solid bar that fades in while collapsing.
                Opacity(
                  opacity: collapseT,
                  child: const ColoredBox(color: AttractionsColors.surface),
                ),
                Positioned(
                  top: topPadding,
                  left: 0,
                  right: 0,
                  height: kToolbarHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      _CircleIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back'.tr,
                        onPressed: Get.back,
                        elevated: !isCollapsed,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AnimatedOpacity(
                          opacity: isCollapsed ? 1 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: Text(
                            normalized.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AttractionsTextStyles.titleMd,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _CircleIconButton(
                        icon: Icons.ios_share_rounded,
                        tooltip: 'Share'.tr,
                        onPressed: onShare,
                        elevated: !isCollapsed,
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                ),
                PositionedDirectional(
                  start: 20,
                  bottom: 20,
                  child: Opacity(
                    opacity: (1 - collapseT * 2).clamp(0.0, 1.0),
                    child: _CategoryPill(
                      icon: normalized.categoryIcon,
                      label: normalized.subtitleCategory,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeroImage extends StatelessWidget {
  const _HeroImage({required this.attraction});

  final AttractionModel attraction;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: AttractionsColors.primaryContainer,
      alignment: Alignment.center,
      child: Icon(
        attraction.categoryIcon,
        size: 64,
        color: AttractionsColors.onPrimaryContainer.withValues(alpha: 0.6),
      ),
    );

    if (attraction.imageUrl.isEmpty) return fallback;

    return CachedNetworkImage(
      imageUrl: AttractionImage.sharpUrl(attraction.imageUrl),
      fit: BoxFit.cover,
      placeholder: (_, _) =>
      const ColoredBox(color: AttractionsColors.surfaceContainerLow),
      errorWidget: (_, _, _) => CachedNetworkImage(
        imageUrl: attraction.imageUrl,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => fallback,
      ),
    );
  }
}

/// Dark gradients at the top (status bar legibility) and bottom (pill).
class _ScrimGradient extends StatelessWidget {
  const _ScrimGradient();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x66000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0x59000000),
          ],
          stops: [0, 0.3, 0.6, 1],
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AttractionsColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: AttractionsTextStyles.labelMd.copyWith(
              color: AttractionsColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.elevated,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AttractionsColors.surfaceContainerLowest,
        shape: const CircleBorder(),
        elevation: elevated ? 2 : 0,
        shadowColor: Colors.black26,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 40,
            child: Icon(icon, size: 22, color: AttractionsColors.onSurface),
          ),
        ),
      ),
    );
  }
}