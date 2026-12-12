import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/profile/presentation/controllers/profile_controller.dart';

import '../../../../theme/app_theme.dart';

class LogoutButton extends GetView<ProfileController>{
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: controller.logout,
        icon: const Icon(Icons.logout),
        label: Text('settings_logout'.tr),
        style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            side: const BorderSide(color: AppColors.error),
            padding: const EdgeInsets.symmetric(vertical: 14)
        ),),
    );
  }
}