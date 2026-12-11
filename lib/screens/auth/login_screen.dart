import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/controllers/auth/login_controller.dart';
import 'package:waylora/screens/auth/forgot_password_screen.dart';
import 'package:waylora/screens/auth/register_screen.dart';
import 'package:waylora/theme/app_theme.dart';

class LoginScreen extends StatelessWidget {
  LoginScreen({super.key});

  final LoginController controller = Get.put(LoginController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: Form(
                key: controller.formKey,
                child: Column(
                  children: [
                    const SizedBox(height: AppSpacing.xl,),

                    Text(
                      'Waylora',
                      style: AppTextStyles.displayLargeMobile.copyWith(
                          color: AppColors.primary
                      ),
                    ),

                    const SizedBox(height: AppSpacing.sm,),

                    Text(
                      'auth_welcome_back'.tr,
                      style: AppTextStyles.headlineLarge,
                    ),

                    const SizedBox(height: AppSpacing.sm,),

                    Text(
                      'auth_login_subtitle'.tr,
                      style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary
                      ),
                    ),

                    const SizedBox(height: AppSpacing.section,),

                    TextFormField(
                      controller: controller.emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(
                        labelText: 'auth_email_label'.tr,
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                      validator: controller.validateEmail,
                    ),

                    const SizedBox(height: AppSpacing.lg,),

                    Obx(() =>
                        TextFormField(
                          controller: controller.passwordController,
                          obscureText: !controller.isPasswordVisible.value,
                          autofillHints: const [AutofillHints.password],
                          decoration: InputDecoration(
                            labelText: 'auth_password_label'.tr,
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: controller.togglePasswordVisibility,
                              icon: Icon(
                                  controller.isPasswordVisible.value ? Icons
                                      .visibility_off_outlined : Icons
                                      .visibility_outlined
                              ),
                            ),
                          ),
                          validator: controller.validatePassword,
                        )),

                    const SizedBox(height: AppSpacing.sm,),

                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () {
                          Get.to(() => ForgotPasswordScreen());
                        },
                        child: Text('auth_forgot_password_q'.tr),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg,),

                    Obx(() =>
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                              onPressed: controller.isGoogleLoading.value ||
                                  controller.isGuestLoading.value ||
                                  controller.isLoading.value
                                  ? null
                                  : controller.login,
                              child: controller.isLoading.value ?
                              const SizedBox(height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.onPrimary,
                                ),
                              ) : Text('auth_login_btn'.tr)
                          ),
                        )),

                    const SizedBox(height: AppSpacing.lg,),


                    Obx(
                          () => SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: controller.isLoading.value ||
                              controller.isGuestLoading.value ||
                              controller.isGoogleLoading.value
                              ? null
                              : controller.signInWithGoogle,
                          child: controller.isGoogleLoading.value
                              ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                              : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                'assets/images/google_icon.png',
                                height: 22,
                                width: 22,
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(
                                  'auth_continue_google'.tr,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md,),

                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: controller.isLoading.value ||
                            controller.isGoogleLoading.value ||
                            controller.isGuestLoading.value
                            ? null : controller.signInAsGuest,
                        child: controller.isGuestLoading.value
                            ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ): Text('auth_continue_guest'.tr),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl,),

                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('auth_no_account'.tr,
                            style: AppTextStyles.bodyMedium,),
                          TextButton(
                            onPressed: () {
                              Get.off(() => RegisterScreen());
                            }, child: Text('auth_create_account'.tr),
                          )
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl,)
                  ],
                )),
          )
      ),
    );
  }
}
