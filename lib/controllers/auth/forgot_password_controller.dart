import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/services/auth_service.dart';

import '../../theme/app_theme.dart';

class ForgotPasswordController extends GetxController{
  final AuthService _authService = AuthService();

  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();

  final isLoading = false.obs;

  String? validateEmail(String? value) {
    if(value == null || value.trim().isEmpty) {
      return 'auth_enter_email'.tr;
    }

    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

    if(!emailRegex.hasMatch(value.trim())) {
      return 'auth_enter_valid_email'.tr;
    }

    return null;
  }

  Future<void> resetPassword() async {
    if(!formKey.currentState!.validate()) {
      return;
    }

    try {
      isLoading.value = true;

      await _authService.resetPassword(
          email: emailController.text.trim());

      Get.snackbar(
        'auth_email_sent_title'.tr,
        'auth_reset_sent_msg'.tr,
        backgroundColor: AppColors.success,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        'auth_request_failed_title'.tr,
        'auth_request_failed_msg'.tr,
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
    emailController.dispose();
    super.onClose();
  }
}