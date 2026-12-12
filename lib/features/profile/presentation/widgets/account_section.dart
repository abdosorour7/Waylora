import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../theme/app_theme.dart';
import '../../../settings/presentation/settings_routes.dart';
import '../screens/edit_profile_screen.dart';

class AccountSection extends StatelessWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'prof_account_settings'.tr,
            style: AppTextStyles.titleLarge,),
          const SizedBox(height: AppSpacing.lg,),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.person_outline,
              color: AppColors.primary,
            ),
            title: Text('prof_personal_info'.tr),
            subtitle: Text('prof_personal_info_desc'.tr),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Get.to(() => EditProfileScreen());
            },
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.settings_outlined,
              color: AppColors.primary,
            ),
            title: Text('settings_title'.tr),
            subtitle: Text('prof_settings_desc'.tr),
            trailing: const Icon(Icons.chevron_right),
            onTap: SettingsRoutes.open,
          ),
        ],
      ),
    );
  }
}
