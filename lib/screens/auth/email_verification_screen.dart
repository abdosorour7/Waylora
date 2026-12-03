import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/controllers/auth/email_verification_controller.dart';
import '../../theme/app_theme.dart';

class EmailVerificationScreen extends StatelessWidget {
  EmailVerificationScreen({super.key});

  final EmailVerificationController controller = Get.put(
      EmailVerificationController());

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: AppSpacing.section),

                Container(
                  height: 120,
                  width: 120,
                  decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      shape: BoxShape.circle
                  ),
                  child: const Icon(Icons.mark_email_unread_outlined,
                    size: 65,
                    color: AppColors.primary,),
                ),

                const SizedBox(height: AppSpacing.section,),

                Text(
                  'Verify Your Email',
                  style: AppTextStyles.headlineLarge,
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: AppSpacing.md,),

                Text(
                  'We have sent a verification link to your email address.',
                  style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: AppSpacing.xl,),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.email_outlined,
                        color: AppColors.primary,
                        size: 28,
                      ),
                      const SizedBox(height: AppSpacing.sm,),
                      Text(
                        email,
                        style: AppTextStyles.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.xl,),

                Text(
                  'Please check your inbox and click the verification link to activate your account.',
                  style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: AppSpacing.section,),

                Obx(() =>
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: controller.isLoading.value
                            ? null
                            : controller
                            .checkVerificationEmail,
                        child: controller.isLoading.value ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.onPrimary,
                          ),
                        ) : const Text("I've Verified My Email"),
                      ),
                    )),

                const SizedBox(height: AppSpacing.md,),

                Obx(() => SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: controller.isResending.value ||
                      controller.secondsRemaining.value > 0
                          ? null
                          : controller.resendVerificationEmail,
                      child: controller.isResending.value ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      ) :  Text(
                          controller.secondsRemaining.value > 0 ?
                          'Resend Email (${controller.secondsRemaining.value}s)': 'Resend Email'),
                    ),
                  )
                ),

                const SizedBox(height: AppSpacing.xl,),

                Text("Didn't receive the email? Check your spam folder.",
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary
                ),
                textAlign: TextAlign.center,
                )
              ],
            ),
          )
      ),
    );
  }
}
