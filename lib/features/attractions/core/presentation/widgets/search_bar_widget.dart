import 'package:flutter/material.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class SearchBarWidget extends StatelessWidget {
  final TextEditingController? controller;
  final String hintText;
  final bool readOnly;
  final bool autofocus;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final bool showClearButton;

  const SearchBarWidget({
    super.key,
    this.controller,
    this.hintText = 'Search museums, bazaars, parks...',
    this.readOnly = false,
    this.autofocus = false,
    this.onTap,
    this.onChanged,
    this.onClear,
    this.showClearButton = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      autofocus: autofocus,
      onTap: onTap,
      onChanged: onChanged,
      style: AttractionsTextStyles.bodyMd,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: AttractionsTextStyles.bodyMd.copyWith(
          color: AttractionsColors.outline,
        ),
        filled: true,
        fillColor: AttractionsColors.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AttractionsColors.onSurfaceVariant,
          size: 20,
        ),
        suffixIcon: showClearButton
            ? IconButton(
                onPressed: onClear,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AttractionsColors.onSurfaceVariant,
                ),
              )
            : null,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: AttractionsColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(
            color: AttractionsColors.primary,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}
