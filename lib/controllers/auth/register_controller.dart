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
      return 'Please enter your first name.';
    }
    return null;
  }

  String? validateLastName(String? value) {
    if (value == null || value
        .trim()
        .isEmpty) {
      return 'Please enter your last name';
    }
    return null;
  }

  String? validateEmail(String? value) {
    if(value == null || value.trim().isEmpty) {
      return 'Please enter your email.';
    }

    final emailRegex = RegExp(
        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if(!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email.';
    }
    return null;
  }

  String? validatePassword(String? value) {
    if(value == null || value.isEmpty) {
      return 'Please enter your password.';
    }

    if(value.length < 8) {
      return 'Password must be at least 8 characters.';
    }

    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Password must contain an uppercase letter.';
    }

    if(!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Password must contain an lowercase letter.';
    }

    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Password must contain a number.' ;
    }

    if (!RegExp(r'[A-Za-z0-9\s]').hasMatch(value)) {
      return 'Password must contain a special character.';
    }

    return null;
  }

  String? validateConfirmPassword(String? value) {
    if(value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }

    if(value != passwordController.text) {
      return 'Password does not match.';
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
      final error = e.toString().toLowerCase();

      if (error.contains('network-request-failed') ||
          error.contains('internet') ||
          error.contains('network')) {
        return;
      }

      Get.snackbar(
        'Login Failed',
        e.toString().replaceFirst('Exception: ', ''),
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