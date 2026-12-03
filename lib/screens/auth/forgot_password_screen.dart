import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/controllers/auth/forgot_password_controller.dart';
import 'package:waylora/theme/app_theme.dart';

class ForgotPasswordScreen extends StatelessWidget {
  ForgotPasswordScreen({super.key});

  final ForgotPasswordController controller = Get.put(
      ForgotPasswordController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('Forgot Password'),
      ),
      body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: Form(
              key: controller.formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.section,),

                  const Icon(
                    Icons.lock_reset,
                    size: 70,
                    color: AppColors.primary,
                  ),

                  const SizedBox(height: AppSpacing.xl,),

                  Text(
                    'Reset Your Password',
                    style: AppTextStyles.headlineLarge,
                  ),

                  const SizedBox(height: AppSpacing.md,),

                  Text(
                    'Enter the email address associated with your account. '
                        'We will send you a link to reset your password. ',
                    style: AppTextStyles.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xl,),

                  TextFormField(
                    controller: controller.emailController,
                    keyboardType: TextInputType.emailAddress,
                    validator: controller.validateEmail,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      hintText: 'Enter your email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),

                  const SizedBox(height: AppSpacing.xl,),

                  Obx(() => SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: controller.isLoading.value
                            ? null : controller.resetPassword,
                        child: controller.isLoading.value
                            ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ) : const Text('Send Reset Link'),
                      ),
                    ))
                ],
              ),
            ),
          )),
    );
  }
}
