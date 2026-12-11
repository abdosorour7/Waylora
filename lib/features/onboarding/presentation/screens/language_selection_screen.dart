import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/core/localization/locale_controller.dart';
import 'package:waylora/features/onboarding/presentation/onboarding_routes.dart';
import 'package:waylora/theme/app_theme.dart';

class LanguageSelectionScreen extends GetView<LocaleController> {
  const LanguageSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final fromSettings = OnboardingRoutes.isFromSettings;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: fromSettings
          ? AppBar(title: Text('settings_language'.tr, style: text.titleLarge))
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!fromSettings) ...[
                const SizedBox(height: AppSpacing.xl),
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.translate_rounded,
                    color: AppColors.primary,
                    size: 32,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text('language_title'.tr, style: text.headlineLarge),
                const SizedBox(height: AppSpacing.sm),
              ],
              Text(
                'language_subtitle'.tr,
                style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xl),
              Obx(() {
                final code = controller.locale.value.languageCode;
                return Column(
                  children: [
                    _LanguageTile(
                      title: 'language_en'.tr,
                      hint: 'language_en_hint'.tr,
                      selected: code == 'en',
                      onTap: () => controller.setLanguage('en'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _LanguageTile(
                      title: 'language_ar'.tr,
                      hint: 'language_ar_hint'.tr,
                      selected: code == 'ar',
                      onTap: () => controller.setLanguage('ar'),
                    ),
                  ],
                );
              }),
              const Spacer(),
              ElevatedButton(
                onPressed: () async {
                  await controller.setLanguage(
                    controller.locale.value.languageCode,
                  );
                  if (fromSettings) {
                    Get.back();
                  } else {
                    Get.offAllNamed(OnboardingRoutes.onboarding);
                  }
                },
                child: Text('continue'.tr),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.title,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $hint',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryContainer : AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.primary : AppColors.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
