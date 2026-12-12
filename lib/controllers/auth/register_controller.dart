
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

  void togglePasswordVisibility() {
    isPasswordVisible.toggle();
  }

  void toggleConfirmPasswordVisibility() {
    isConfirmPasswordVisible.toggle();
  }

  String? validateFirstName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your first name.';
    }
    return null;
  }

  String? validateLastName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your last name.';
    }
    return null;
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

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password.';
    }

    if (value.length < 8) {
      return 'Password must be at least 8 characters.';
    }

    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Password must contain an uppercase letter.';
    }

    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Password must contain a lowercase letter.';
    }

    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Password must contain a number.';
    }

    // At least one special character is required.
    if (!RegExp(r'[^A-Za-z0-9\s]').hasMatch(value)) {
      return 'Password must contain a special character.';
    }

    return null;
  }

  String? validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }

    if (value != passwordController.text) {
      return 'Password does not match.';
    }

    return null;
  }

  Future<void> register() async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    try {
      isLoading.value = true;

      await _authService.register(
        firstName: firstNameController.text.trim(),
        lastName: lastNameController.text.trim(),
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      _showSnackbar(
        title: 'Registration Successful',
        message: 'Your account has been created. Please verify your email.',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );

      Get.off(
            () => EmailVerificationScreen(),
      );
    } catch (e) {
      final error = e.toString().toLowerCase();

      debugPrint('Registration error: $e');

      if (error.contains('network-request-failed') ||
          error.contains('internet') ||
          error.contains('network')) {
        _showSnackbar(
          title: 'Connection Problem',
          message: 'Please check your internet connection and try again.',
          backgroundColor: AppColors.error,
          icon: Icons.wifi_off_rounded,
        );
      } else if (error.contains('email-already-in-use')) {
        _showSnackbar(
          title: 'Email Already Registered',
          message: 'An account with this email already exists. Please log in.',
          backgroundColor: AppColors.warning,
          icon: Icons.warning_amber_rounded,
        );
      } else if (error.contains('weak-password')) {
        _showSnackbar(
          title: 'Weak Password',
          message: 'Please choose a stronger password and try again.',
          backgroundColor: AppColors.warning,
          icon: Icons.warning_amber_rounded,
        );
      } else if (error.contains('invalid-email')) {
        _showSnackbar(
          title: 'Invalid Email',
          message: 'Please enter a valid email address.',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline,
        );
      } else {
        _showSnackbar(
          title: 'Registration Failed',
          message: 'Unable to create your account. Please try again later.',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline,
        );
      }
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
