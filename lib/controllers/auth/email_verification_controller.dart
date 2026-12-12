import 'package:waylora/core/localization/error_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/screens/auth/login_screen.dart';
import 'package:waylora/services/auth_service.dart';
import 'package:waylora/theme/app_theme.dart';

class EmailVerificationController extends GetxController{
  final AuthService _authService = AuthService();

  final isLoading = false.obs;
  final isResending = false.obs;
  final secondsRemaining = 0.obs;

  Timer? _cooldownTimer;

  Future<void> resendVerificationEmail() async {
    if(isResending.value || secondsRemaining.value > 0){
      return;
    }

    isResending.value = true;
    startCooldown();

    try{
      await _authService.resendEmailVerification();

      Get.snackbar(
          'auth_email_sent_title'.tr,
          'auth_verify_resent_msg'.tr,
          backgroundColor: AppColors.success,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM
      );
    } catch (e) {
      final error = e.toString();

      String message;

      if (error.contains('too-many-requests')) {
        message = 'auth_too_many_requests_wait'.tr;
      } else {
        message = 'auth_verify_send_failed_msg'.tr;
      }

      Get.snackbar(
          'auth_verify_send_failed_title'.tr,
          message,
          backgroundColor: AppColors.error,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM
      );
    } finally {
      isResending.value = false;
    }
  }

  void startCooldown() {
    secondsRemaining.value = 60;

    _cooldownTimer?.cancel();

    _cooldownTimer = Timer.periodic(
      const Duration(seconds: 1),
          (timer) {
        if (secondsRemaining.value > 0) {
          secondsRemaining.value --;
        }else {
          timer.cancel();
        }
      },
    );
  }

  Future<void> checkVerificationEmail() async {
    try {
      isLoading.value = true;

      final isVerified = await _authService.checkEmailVerification();

      if (!isVerified) {
        Get.snackbar(
            'auth_not_verified_title'.tr,
            'auth_not_verified_msg'.tr,
            snackPosition: SnackPosition.BOTTOM
        );
        return;
      }

      await _authService.logout();

      Get.snackbar(
          'auth_email_verified_title'.tr,
          'auth_email_verified_msg'.tr,
          backgroundColor: AppColors.success,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM
      );

      Get.off(() => LoginScreen());
    } catch (e) {
      Get.snackbar(
          'auth_verification_error_title'.tr,
          errorText(e),
          backgroundColor: AppColors.error,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _cooldownTimer?.cancel();
    super.onClose();
  }
}