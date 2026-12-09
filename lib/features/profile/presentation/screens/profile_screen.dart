import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/profile/presentation/controllers/profile_controller.dart';
import 'package:waylora/features/profile/presentation/widgets/account_section.dart';
import 'package:waylora/features/profile/presentation/widgets/logout_button.dart';
import 'package:waylora/theme/app_theme.dart';

import '../widgets/profile_header.dart';

class ProfileScreen extends GetView<ProfileController> {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('My Profile',
          style: AppTextStyles.headlineMedium,
        ),
        leading: IconButton(
            onPressed: Get.back,
            icon: const Icon(Icons.arrow_back)),
      ),
      // body: Obx(() {
      //   if (controller.isLoading.value) {
      //     return const Center(
      //       child: CircularProgressIndicator(
      //         color: AppColors.primary,
      //       ),
      //     );
      //   }
      //   return SingleChildScrollView(
      //     padding: const EdgeInsets.all(AppSpacing.pageMargin),
      //     child: Column(
      //       children: [
      //         const ProfileScreen(),
      //         const SizedBox(height: AppSpacing.xl,),
      //         const AccountSection(),
      //         const SizedBox(height: AppSpacing.xl,),
      //         const LogoutButton(),
      //       ],
      //     ),
      //   );
      // }),

      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(
            child: CircularProgressIndicator(
              color: AppColors.primary,
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Column(
            children: [
              const ProfileHeader(),
              const SizedBox(height: AppSpacing.xl),
              const AccountSection(),
              const SizedBox(height: AppSpacing.xl),
              const LogoutButton(),
            ],
          ),
        );
      }),
    );
  }
}

