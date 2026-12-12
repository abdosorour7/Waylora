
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

  // Handles network and authentication errors without exposing exceptions.
  void _handleLoginError(dynamic error, String action) {
    final errorMessage = error.toString().toLowerCase();

    debugPrint('$action error: $error');

    if (errorMessage.contains('network-request-failed') ||
        errorMessage.contains('internet') ||
        errorMessage.contains('network')) {
      _showSnackbar(
        title: 'Connection Problem',
        message:
        'Please check your internet connection and try again.',
        backgroundColor: AppColors.error,
        icon: Icons.wifi_off_rounded,
      );
      return;
    }

    String message = 'Something went wrong. Please try again later.';

    if (errorMessage.contains('user-not-found') ||
        errorMessage.contains('wrong-password') ||
        errorMessage.contains('invalid-credential') ||
        errorMessage.contains('invalid-login-credentials')) {
      message = 'Incorrect email or password. Please try again.';
    } else if (errorMessage.contains('user-disabled')) {
      message =
      'This account has been disabled. Please contact support.';
    } else if (errorMessage.contains('too-many-requests')) {
      message =
      'Too many attempts. Please wait a while before trying again.';
    }

    _showSnackbar(
      title: 'Login Failed',
      message: message,
      backgroundColor: AppColors.error,
      icon: Icons.error_outline,
    );
  }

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

      _showSnackbar(
        title: 'Login Successful',
        message: 'Welcome back to Waylora!',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );

      Get.offAllNamed('/home');
    } catch (e) {
      _handleLoginError(e, 'Email login');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> signInWithGoogle() async {
    try {
      isGoogleLoading.value = true;

      await _authService.signInWithGoogle();

      _showSnackbar(
        title: 'Login Successful',
        message: 'Welcome to Waylora!',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );

      Get.offAllNamed('/home');
    } catch (e) {
      _handleLoginError(e, 'Google login');
    } finally {
      isGoogleLoading.value = false;
    }
  }

  Future<void> signInAsGuest() async {
    try {
      isGuestLoading.value = true;

      await _authService.signInAsGuest();

      _showSnackbar(
        title: 'Guest Login Successful',
        message: 'Welcome to Waylora! Enjoy exploring as a guest.',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );

      Get.offAllNamed('/home');
    } catch (e) {
      _handleLoginError(e, 'Guest login');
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
