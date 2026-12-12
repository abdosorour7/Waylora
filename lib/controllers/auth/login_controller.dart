import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/core/localization/error_text.dart';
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
      return 'auth_enter_email'.tr;
    }

    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

    if (!emailRegex.hasMatch(value.trim())) {
      return 'auth_enter_valid_email'.tr;
    }

    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'auth_enter_password'.tr;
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
        'auth_login_success_title'.tr,
        'auth_login_welcome_back_msg'.tr,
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
        'auth_login_failed_title'.tr,
        errorText(e),
        backgroundColor: AppColors.error,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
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
        'auth_login_success_title'.tr,
        'auth_login_welcome_msg'.tr,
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

      if (error.contains('canceled') || error.contains('cancelled')) {
        Get.snackbar(
          'auth_signin_cancelled_title'.tr,
          'auth_signin_cancelled_msg'.tr,
          snackPosition: SnackPosition.BOTTOM,
        );
      } else {
        Get.snackbar(
          'auth_google_failed_title'.tr,
          'auth_something_wrong'.tr,
          backgroundColor: AppColors.error,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      isGoogleLoading.value = false;
    }
  }

  Future<void> signInAsGuest() async {
    try {
      isGuestLoading.value = true;

      await _authService.signInAsGuest();

      Get.snackbar(
        'auth_guest_success_title'.tr,
        'auth_guest_success_msg'.tr,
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
        'auth_guest_failed_title'.tr,
        'auth_something_wrong'.tr,
        backgroundColor: AppColors.error,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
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