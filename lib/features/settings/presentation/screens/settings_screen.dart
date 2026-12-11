import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/core/localization/locale_controller.dart';
import 'package:waylora/features/onboarding/presentation/onboarding_routes.dart';
import 'package:waylora/features/settings/presentation/controllers/settings_controller.dart';
import 'package:waylora/features/settings/presentation/widgets/settings_group.dart';
import 'package:waylora/theme/app_theme.dart';

class SettingsScreen extends GetView<SettingsController> {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final locale = Get.find<LocaleController>();

    return Scaffold(
      appBar: AppBar(title: Text('settings_title'.tr, style: text.titleLarge)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pageMargin),
        children: [
          SettingsGroup(
            title: 'settings_preferences'.tr,
            children: [
              Obx(
                    () => SettingsTile(
                  icon: Icons.language_rounded,
                  title: 'settings_language'.tr,
                  value: locale.isArabic ? 'language_ar'.tr : 'language_en'.tr,
                  onTap: OnboardingRoutes.openLanguageFromSettings,
                ),
              ),
              Obx(
                    () => SettingsTile(
                  icon: Icons.favorite_border_rounded,
                  title: 'settings_interests'.tr,
                  value: 'settings_interests_count'.trParams({
                    'n': '${controller.interestsCount.value}',
                  }),
                  onTap: controller.editInterests,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.section),
          SettingsGroup(
            title: 'settings_notifications'.tr,
            children: [
              Obx(
                    () => SettingsTile(
                  icon: Icons.notifications_none_rounded,
                  title: 'settings_nearby_alerts'.tr,
                  subtitle: 'settings_nearby_alerts_desc'.tr,
                  trailing: Switch(
                    value: controller.nearbyAlerts.value,
                    onChanged: controller.setNearbyAlerts,
                    thumbColor: const WidgetStatePropertyAll(Colors.white),
                    trackColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                          ? AppColors.primary
                          : AppColors.outline,
                    ),
                  ),
                  onTap: () => controller.setNearbyAlerts(
                    !controller.nearbyAlerts.value,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.section),
          SettingsGroup(
            title: 'settings_about'.tr,
            children: [
              SettingsTile(
                icon: Icons.info_outline_rounded,
                title: 'settings_version'.tr,
                value: '1.0.0',
              ),
            ],
          ),
          if (controller.isSignedIn) ...[
            const SizedBox(height: AppSpacing.section),
            OutlinedButton.icon(
              onPressed: controller.logout,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: Text('settings_logout'.tr),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
