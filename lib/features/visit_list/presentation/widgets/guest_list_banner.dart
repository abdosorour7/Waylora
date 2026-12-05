import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Tells guests their list is tied to this guest session.
class GuestListBanner extends StatelessWidget {
  const GuestListBanner({super.key});

  static const String _message =
      "You're exploring as a guest. Create an account to keep your list "
      'after you sign out.';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AttractionsColors.accentContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: AttractionsColors.onAccentContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _message.tr,
              style: AttractionsTextStyles.bodySm.copyWith(
                color: AttractionsColors.onAccentContainer,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
