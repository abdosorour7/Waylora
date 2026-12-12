import 'package:waylora/core/localization/error_text.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/screens/auth/email_verification_screen.dart';
import 'package:waylora/services/auth_service.dart';
import 'package:waylora/theme/app_theme.dart';

class RegisterController extends GetxController {
  final formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();

  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final isLoading = false.obs;
  final isPasswordVisible = false.obs;
  final isConfirmPasswordVisible = false.obs;

  void togglePasswordVisibility() {
    isPasswordVisible.toggle();
  }

  void toggleConfirmPasswordVisibility() {
    isConfirmPasswordVisible.toggle();
  }

  String? validateFirstName(String? value) {
    if (value == null || value
        .trim()
        .isEmpty) {
      return 'auth_enter_first_name'.tr;
    }
    return null;
  }

  String? validateLastName(String? value) {
    if (value == null || value
        .trim()
        .isEmpty) {
      return 'auth_enter_last_name'.tr;
    }
    return null;
  }

  String? validateEmail(String? value) {
    if(value == null || value.trim().isEmpty) {
      return 'auth_enter_email'.tr;
    }

    final emailRegex = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if(!emailRegex.hasMatch(value.trim())) {
      return 'auth_enter_valid_email'.tr;
    }
    return null;
  }

  String? validatePassword(String? value) {
    if(value == null || value.isEmpty) {
      return 'auth_enter_password'.tr;
    }

    if(value.length < 8) {
      return 'auth_pw_min_length'.tr;
    }

    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'auth_pw_uppercase'.tr;
    }

    if(!RegExp(r'[a-z]').hasMatch(value)) {
      return 'auth_pw_lowercase'.tr;
    }

    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'auth_pw_number'.tr ;
    }

    if (!RegExp(r'[A-Za-z0-9\s]').hasMatch(value)) {
      return 'auth_pw_special'.tr;
    }

    return null;
  }

  String? validateConfirmPassword(String? value) {
    if(value == null || value.isEmpty) {
      return 'auth_confirm_password_prompt'.tr;
    }

    if(value != passwordController.text) {
      return 'auth_pw_mismatch'.tr;
    }

    return null;
  }

  Future<void> register() async {
    if(!formKey.currentState!.validate()) {
      return;
    }

    try {
      isLoading.value = true;

      await _authService.register(
          firstName: firstNameController.text.trim(),
          lastName: lastNameController.text.trim(),
          email: emailController.text.trim(),
          password: passwordController.text.trim());

      Get.off(
            () => EmailVerificationScreen(),
      );

      // Get.snackbar(
      //   'Success',
      //   'Account created successfully. Please verify your email.',
      //   backgroundColor: AppColors.success,
      //   colorText: Colors.white,
      //   snackPosition: SnackPosition.BOTTOM
      // );

    } catch (e) {
      Get.snackbar(
        'auth_register_failed_title'.tr,
        errorText(e),
        backgroundColor: AppColors.error,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();

    super.onClose();
  }
}