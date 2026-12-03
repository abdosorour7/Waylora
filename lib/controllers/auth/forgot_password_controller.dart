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
      return 'Please enter your email.';
    }
    
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

    if(!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email.';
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
        'Email Sent',
        'If an account exists for this email, you can use the password reset link sent to it.',
        backgroundColor: AppColors.success,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        'Request Failed',
        'Unable to process your request. Please try again later.',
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