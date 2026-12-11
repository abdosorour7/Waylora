import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../theme/app_theme.dart';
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
            'Account Setting',
            style: AppTextStyles.titleLarge,),
          const SizedBox(height: AppSpacing.lg,),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.person_outline,
              color: AppColors.primary,
            ),
            title: const Text('Personal Information'),
            subtitle: const Text('Edit your personal details'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Get.to(() => EditProfileScreen());
            },
          )
        ],
      ),
    );
  }
}
