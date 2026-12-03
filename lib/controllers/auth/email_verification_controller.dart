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
        'Email Sent',
        'A new verification email has been sent.',
        backgroundColor: AppColors.success,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM
      );
    } catch (e) {
      final error = e.toString();

      String message;

      if (error.contains('too-many-requests')) {
        message = 'Too many requests. Please wait a while before trying again.';
      } else {
        message = 'Unable to send the verification email. Please try again later';
      }

      Get.snackbar(
          'Unable to Send Email',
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
          'Not Verified Yet',
          'Please verify your email before continuing.',
          snackPosition: SnackPosition.BOTTOM
        );
        return;
      }

      await _authService.logout();

      Get.snackbar(
        'Email Verified',
        'Your email is verified. Please log in.',
        backgroundColor: AppColors.success,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM
      );

      Get.off(() => LoginScreen());
    } catch (e) {
      Get.snackbar(
        'Verification Error',
        e.toString().replaceFirst('Exception: ', ''),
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