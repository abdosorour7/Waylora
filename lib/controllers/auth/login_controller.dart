import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/services/auth_service.dart';
import '../../theme/app_theme.dart';

class LoginController extends GetxController {
  final AuthService _authService = AuthService();

  final formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  final isLoading = false.obs;
  final isGoogleLoading = false.obs;
  final isGuestLoading = false.obs;
  final isPasswordVisible = false.obs;

  void togglePasswordVisibility() {
    isPasswordVisible.toggle();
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

    return null;
  }

  Future<void> login() async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    try {
      isLoading.value = true;

      await _authService.login(
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      Get.snackbar(
        'Login Successful',
        'Welcome back to Waylora!',
        backgroundColor: AppColors.success,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );

      Get.offAllNamed('/home');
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

  Future<void> signInWithGoogle() async {
    try {
      isGoogleLoading.value = true;

      await _authService.signInWithGoogle();

      Get.snackbar(
        'Login Successful',
        'Welcome to Waylora!',
        backgroundColor: AppColors.success,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );

      Get.offAllNamed('/home');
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
      isGoogleLoading.value = false;
    }
  }

  Future<void> signInAsGuest() async {
    try {
      isGuestLoading.value = true;

      await _authService.signInAsGuest();

      Get.snackbar(
        'Guest Login Successful',
        'Welcome to Waylora! Enjoy exploring as a guest.',
        backgroundColor: AppColors.success,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );

      Get.offAllNamed('/home');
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
      isGuestLoading.value = false;
    }
  }

  @override
  void onClose() {
    emailController.dispose();
    passwordController.dispose();
    super.onClose();
  }
}