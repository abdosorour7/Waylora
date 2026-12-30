import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';

/// Displays an attraction's network image, falling back to a styled
/// category-specific gradient and icon when the URL is empty or fails to load.
class AttractionImage extends StatelessWidget {
  final String imageUrl;
  final String category;
  final double iconSize;
  final int? memCacheWidth;
  final BoxFit fit;

  const AttractionImage({
    super.key,
    required this.imageUrl,
    required this.category,
    this.iconSize = 32,
    this.memCacheWidth,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = _CategoryPlaceholder(
      category: category,
      iconSize: iconSize,
    );

    if (imageUrl.trim().isEmpty) return fallback;

    Widget load(String url, Widget onError) => CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      memCacheWidth: memCacheWidth == null ? null : memCacheWidth! * 2,
      placeholder: (_, __) =>
      const ColoredBox(color: AttractionsColors.surfaceContainerLow),
      errorWidget: (_, __, ___) => onError,
    );

    final sharp = sharpUrl(imageUrl);
    if (sharp == imageUrl) return load(imageUrl, fallback);
    return load(sharp, load(imageUrl, fallback));
  }

  /// The places service sends 250–330 px Wikimedia thumbnails, which look soft
  /// on phone screens. Asks for a larger one of the same picture.
  static String sharpUrl(String url) =>
      url.replaceFirst(RegExp(r'/(250|330|400)px-'), '/960px-');
}

class _CategoryPlaceholder extends StatelessWidget {
  final String category;
  final double iconSize;

  const _CategoryPlaceholder({
    required this.category,
    required this.iconSize,
  });

  @override
  Widget build(BuildContext context) {
    final style = _styleForCategory(category);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [style.startColor, style.endColor],
        ),
      ),
      child: Center(
        child: Icon(
          style.icon,
          size: iconSize,
          color: style.iconColor,
        ),
      ),
    );
  }

  static _CategoryVisual _styleForCategory(String category) {
    switch (category) {
      case 'Museums':
        return const _CategoryVisual(
          icon: Icons.museum_outlined,
          startColor: Color(0xFFE0EEF5),
          endColor: Color(0xFFC5DFEE),
          iconColor: Color(0xFF1E5673),
        );
      case 'Food':
        return const _CategoryVisual(
          icon: Icons.restaurant_outlined,
          startColor: Color(0xFFFEF3C7),
          endColor: Color(0xFFFDE0A1),
          iconColor: Color(0xFF9A4D0B),
        );
      case 'Nature':
        return const _CategoryVisual(
          icon: Icons.park_outlined,
          startColor: Color(0xFFDCFCE7),
          endColor: Color(0xFFBBF0CE),
          iconColor: Color(0xFF166534),
        );
      case 'Religious Sites':
        return const _CategoryVisual(
          icon: Icons.mosque_outlined,
          startColor: Color(0xFFEDE9FE),
          endColor: Color(0xFFD8D0FA),
          iconColor: Color(0xFF5B3A9E),
        );
      case 'Shopping':
        return const _CategoryVisual(
          icon: Icons.shopping_bag_outlined,
          startColor: Color(0xFFFCE7F3),
          endColor: Color(0xFFF9CBE4),
          iconColor: Color(0xFF9D2463),
        );
      default: // History & general landmarks
        return const _CategoryVisual(
          icon: Icons.account_balance_outlined,
          startColor: AttractionsColors.primaryContainer,
          endColor: Color(0xFFCDE2DA),
          iconColor: AttractionsColors.onPrimaryContainer,
        );
    }
  }
}

class _CategoryVisual {
  final IconData icon;
  final Color startColor;
  final Color endColor;
  final Color iconColor;

  const _CategoryVisual({
    required this.icon,
    required this.startColor,
    required this.endColor,
    required this.iconColor,
  });
}