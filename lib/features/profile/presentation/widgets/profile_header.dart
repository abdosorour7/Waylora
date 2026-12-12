import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/profile/presentation/controllers/profile_controller.dart';

import '../../../../theme/app_theme.dart';

class ProfileHeader extends GetView<ProfileController>{
  const ProfileHeader({super.key});

  @override
  Widget build(BuildContext context){
    return Obx(() {
      return Column(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 52,
                backgroundColor: AppColors.primaryContainer,
                backgroundImage: controller.photoUrl.value.isNotEmpty
                    ? NetworkImage(controller.photoUrl.value)
                    : null,
                child: controller.photoUrl.value.isEmpty
                    ? const Icon(
                  Icons.person,
                  size: 52,
                  color: AppColors.primary,
                ) : null,
              ),
              if (!controller.isGuest.value)
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: InkWell(
                    onTap: controller.pickProfileImage,
                    child: const CircleAvatar(
                      radius: 17,
                      backgroundColor: AppColors.primary,
                      child: Icon(Icons.camera_alt,
                        size: 17,
                        color: Colors.white,),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md,),
          Text(
            controller.isGuest.value
                ? 'prof_guest_user'.tr
                : '${controller.firstName.value} ${controller.lastName.value}'
                .trim(),
            style: AppTextStyles.headlineLarge,
          ),

          const SizedBox(height: AppSpacing.xs,),
          Text(
            controller.email.value.isEmpty
                ? 'prof_guest_account'.tr
                : controller.email.value,
            style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary
            ),
          )
        ],
      );
    });
  }
}