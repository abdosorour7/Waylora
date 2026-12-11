import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Description text that collapses to [collapsedMaxLines] and offers
/// "Read more" only when the text is actually longer than that.
class DetailsAboutSection extends StatelessWidget {
  const DetailsAboutSection({
    super.key,
    required this.description,
    required this.isExpanded,
    required this.onToggle,
  });

  final String description;
  final bool isExpanded;
  final VoidCallback onToggle;

  static const int collapsedMaxLines = 4;

  @override
  Widget build(BuildContext context) {
    final style = AttractionsTextStyles.bodyMd.copyWith(
      height: 1.6,
      color: AttractionsColors.onSurfaceVariant,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: description, style: style),
          maxLines: collapsedMaxLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final isLong = painter.didExceedMaxLines;
        painter.dispose();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional.topStart,
              child: Text(
                description,
                style: style,
                maxLines: isExpanded ? null : collapsedMaxLines,
                overflow: isExpanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
            ),
            if (isLong)
              TextButton(
                onPressed: onToggle,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 40),
                  foregroundColor: AttractionsColors.primary,
                  textStyle: AttractionsTextStyles.labelLg,
                ),
                child: Text(isExpanded ? 'details_show_less'.tr : 'details_read_more'.tr),
              ),
          ],
        );
      },
    );
  }
}
