
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/services/auth_service.dart';

import '../../theme/app_theme.dart';

class ForgotPasswordController extends GetxController {
  final AuthService _authService = AuthService();

  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();

  final isLoading = false.obs;

  // Unified Snackbar Style
  void _showSnackbar({
    required String title,
    required String message,
    required Color backgroundColor,
    required IconData icon,
  }) {
    Get.snackbar(
      title,
      message,
      backgroundColor: backgroundColor,
      colorText: Colors.white,
      snackPosition: SnackPosition.BOTTOM,
      snackStyle: SnackStyle.FLOATING,
      borderRadius: AppRadius.normal,
      margin: const EdgeInsets.all(AppSpacing.lg),
      duration: const Duration(seconds: 3),
      icon: Icon(
        icon,
        color: Colors.white,
      ),
    );
  }

  String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your email.';
    }

    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

    if (!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email.';
    }

    return null;
  }

  Future<void> resetPassword() async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    try {
      isLoading.value = true;

      await _authService.resetPassword(
        email: emailController.text.trim(),
      );

      _showSnackbar(
        title: 'Email Sent',
        message:
        'If an account exists for this email, you can use the password reset link sent to it.',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );
    } catch (e) {
      debugPrint('Password reset error: $e');

      _showSnackbar(
        title: 'Request Failed',
        message: 'Unable to process your request. Please try again later.',
        backgroundColor: AppColors.error,
        icon: Icons.error_outline,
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
