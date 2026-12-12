
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:waylora/services/auth_service.dart';
import 'package:waylora/services/cloudinary_service.dart';
import 'package:waylora/services/user_service.dart';
import 'package:waylora/services/network_service.dart';
import 'package:waylora/theme/app_theme.dart';

import '../../../../screens/auth/login_screen.dart';

class ProfileController extends GetxController {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final CloudinaryService _cloudinaryService = CloudinaryService();
  final NetworkService _networkService = Get.find<NetworkService>();

  final ImagePicker _imagePicker = ImagePicker();

  final isLoading = false.obs;
  final isSaving = false.obs;
  final isUploadingImage = false.obs;

  final firstName = ''.obs;
  final lastName = ''.obs;
  final email = ''.obs;
  final photoUrl = ''.obs;

  final isGuest = false.obs;

  // Unified Snackbar Style
  void _showSnackbar({
    required String title,
    required String message,
    required Color backgroundColor,
    required IconData icon,
    Duration duration = const Duration(seconds: 3),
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
      duration: duration,
      icon: Icon(
        icon,
        color: Colors.white,
      ),
    );
  }

  @override
  void onInit() {
    super.onInit();
    loadProfile();
  }

  Future<void> loadProfile() async {
    try {
      isLoading.value = true;

      // Reset old data first
      firstName.value = '';
      lastName.value = '';
      email.value = '';
      photoUrl.value = '';

      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        isGuest.value = false;
        return;
      }

      isGuest.value = user.isAnonymous;

      // Guest account
      if (user.isAnonymous) {
        firstName.value = 'Guest';
        return;
      }

      // Normal authenticated account
      email.value = user.email ?? '';
      photoUrl.value = user.photoURL ?? '';

      final profile = await _userService.getUserProfile(user.uid);

      if (profile == null) {
        // Fallback if Firestore profile doesn't exist
        final displayName = user.displayName?.trim() ?? '';

        if (displayName.isNotEmpty) {
          final parts = displayName.split(RegExp(r'\s+'));
          firstName.value = parts.first;

          if (parts.length > 1) {
            lastName.value = parts.skip(1).join(' ');
          }
        }

        return;
      }

      firstName.value = profile['firstName'] ?? '';
      lastName.value = profile['lastName'] ?? '';
      email.value = profile['email'] ?? user.email ?? '';
      photoUrl.value = profile['photoUrl'] ?? user.photoURL ?? '';

    } catch (e) {
      debugPrint('Load profile error: $e');

      _showSnackbar(
        title: 'Profile Error',
        message: 'Unable to load your profile. Please try again.',
        backgroundColor: AppColors.error,
        icon: Icons.error_outline,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> updateProfile({
    String? newFirstName,
    String? newLastName,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || isGuest.value) {
      return false;
    }

    if (!await _networkService.checkConnection()) {
      return false;
    }

    final updates = <String, dynamic>{};

    if (newFirstName != null && newFirstName.trim().isNotEmpty) {
      updates['firstName'] = newFirstName.trim();
    }

    if (newLastName != null && newLastName.trim().isNotEmpty) {
      updates['lastName'] = newLastName.trim();
    }

    if (updates.isEmpty) return false;

    try {
      isSaving.value = true;

      await _userService.updateUserProfile(
        uid: user.uid,
        firstName: updates['firstName'] ?? firstName.value,
        lastName: updates['lastName'] ?? lastName.value,
      );

      firstName.value = updates['firstName'] ?? firstName.value;
      lastName.value = updates['lastName'] ?? lastName.value;

      _showSnackbar(
        title: 'Success',
        message: 'Your profile has been updated successfully.',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );

      return true;
    } catch (e) {
      debugPrint('Update profile error: $e');

      if (_networkService.isNetworkError(e)) {
        _networkService.showNoInternetMessage();
      } else {
        _showSnackbar(
          title: 'Update Failed',
          message: 'Unable to update your profile. Please try again.',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline,
        );
      }

      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> pickProfileImage() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || isGuest.value) return;

    if (!await _networkService.checkConnection()) {
      return;
    }

    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (image == null) return;

      isUploadingImage.value = true;

      final uploadedUrl =
      await _cloudinaryService.uploadProfileImage(image);

      await _userService.updateUserProfile(
        uid: user.uid,
        firstName: firstName.value,
        lastName: lastName.value,
        photoUrl: uploadedUrl,
      );

      photoUrl.value = uploadedUrl;

      _showSnackbar(
        title: 'Success',
        message: 'Your profile picture has been updated.',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );
    } catch (e) {
      debugPrint('Profile image upload error: $e');

      if (_networkService.isNetworkError(e)) {
        _networkService.showNoInternetMessage();
      } else {
        _showSnackbar(
          title: 'Upload Failed',
          message: 'Unable to upload your profile picture. Please try again.',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline,
        );
      }
    } finally {
      isUploadingImage.value = false;
    }
  }

  Future<void> removeProfileImage() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || isGuest.value) return;

    if (!await _networkService.checkConnection()) {
      return;
    }

    if (photoUrl.value.isEmpty) {
      _showSnackbar(
        title: 'No Photo',
        message: 'There is no profile picture to remove.',
        backgroundColor: AppColors.warning,
        icon: Icons.warning_amber_rounded,
      );
      return;
    }

    try {
      isUploadingImage.value = true;

      await _userService.updateUserProfile(
        uid: user.uid,
        firstName: firstName.value,
        lastName: lastName.value,
        photoUrl: '',
      );

      photoUrl.value = '';

      _showSnackbar(
        title: 'Success',
        message: 'Your profile picture has been removed.',
        backgroundColor: AppColors.success,
        icon: Icons.check_circle_outline,
      );
    } catch (e) {
      debugPrint('Remove profile image error: $e');

      if (_networkService.isNetworkError(e)) {
        _networkService.showNoInternetMessage();
      } else {
        _showSnackbar(
          title: 'Removal Failed',
          message: 'Unable to remove your profile picture. Please try again.',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline,
        );
      }
    } finally {
      isUploadingImage.value = false;
    }
  }

  Future<void> logout() async {
    try {
      isSaving.value = true;

      await _authService.logout();

      Get.offAll(() => LoginScreen());
    } catch (e) {
      debugPrint('Logout error: $e');

      if (_networkService.isNetworkError(e)) {
        _networkService.showNoInternetMessage();
      } else {
        _showSnackbar(
          title: 'Logout Failed',
          message: 'Unable to log out. Please try again.',
          backgroundColor: AppColors.error,
          icon: Icons.error_outline,
        );
      }
    } finally {
      isSaving.value = false;
    }
  }
}
