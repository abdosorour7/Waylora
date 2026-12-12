
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/screens/auth/login_screen.dart';
import 'package:waylora/services/auth_service.dart';
import 'package:waylora/theme/app_theme.dart';

class EmailVerificationController extends GetxController {
  final AuthService _authService = AuthService();

  final isLoading = false.obs;
  final isResending = false.obs;
  final secondsRemaining = 0.obs;

  Timer? _cooldownTimer;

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

  Future<void> resendVerificationEmail() async {
    if (isResending.value || secondsRemaining.value > 0) {
      return;
    }

    isResending.value = true;
    startCooldown();

    try {
      await _authService.resendEmailVerification();

      _showSnackbar(
        title: 'Email Sent',
        message: 'A new verification email has been sent.',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );
    } catch (e) {
      final error = e.toString();

      debugPrint('Resend verification email error: $error');

      String message;

      if (error.contains('too-many-requests')) {
        message =
        'Too many requests. Please wait a while before trying again.';
      } else {
        message =
        'Unable to send the verification email. Please try again later.';
      }

      _showSnackbar(
        title: 'Unable to Send Email',
        message: message,
        backgroundColor: AppColors.error,
        icon: Icons.error_outline,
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
          secondsRemaining.value--;
        } else {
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
        _showSnackbar(
          title: 'Not Verified Yet',
          message: 'Please verify your email before continuing.',
          backgroundColor: AppColors.warning,
          icon: Icons.warning_amber_rounded,
        );
        return;
      }

      await _authService.logout();

      _showSnackbar(
        title: 'Email Verified',
        message: 'Your email is verified. Please log in.',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );

      Get.off(() => LoginScreen());
    } catch (e) {
      debugPrint('Email verification error: $e');

      _showSnackbar(
        title: 'Verification Error',
        message:
        'Something went wrong while checking your email. Please try again.',
        backgroundColor: AppColors.error,
        icon: Icons.error_outline,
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
