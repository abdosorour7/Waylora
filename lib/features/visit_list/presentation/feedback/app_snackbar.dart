import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Space to leave below a snackbar so it doesn't cover a bottom bar.
abstract final class SnackbarOffset {
  static const double none = 16;
  static const double aboveBottomBar = 96;
}

/// Short, dismissible confirmation with an optional action (e.g. "Undo").
void showAppSnackbar(
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  double bottomOffset = SnackbarOffset.aboveBottomBar,
}) {
  // Newest message wins: drop anything shown or queued, so quick repeated
  // actions don't leave a backlog of stale snackbars.
  Get.closeAllSnackbars();
  Get.rawSnackbar(
    messageText: Text(
      message,
      style: AttractionsTextStyles.bodyMd.copyWith(
        color: AttractionsColors.onPrimary,
      ),
    ),
    mainButton: actionLabel == null
        ? null
        : TextButton(
            onPressed: () {
              Get.closeCurrentSnackbar();
              onAction?.call();
            },
            style: TextButton.styleFrom(
              foregroundColor: AttractionsColors.primaryContainer,
              textStyle: AttractionsTextStyles.labelLg,
            ),
            child: Text(actionLabel),
          ),
    snackPosition: SnackPosition.BOTTOM,
    backgroundColor: AttractionsColors.onSurface,
    margin: EdgeInsets.fromLTRB(16, 0, 16, bottomOffset),
    borderRadius: 12,
    duration: Duration(seconds: actionLabel == null ? 2 : 4),
  );
}
