import 'package:flutter/material.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// A titled block on the details page (About, Location, Opening hours…).
class DetailsSection extends StatelessWidget {
  const DetailsSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: AttractionsTextStyles.headlineMd),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}
