import 'package:waylora/core/localization/error_text.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:waylora/services/auth_service.dart';
import 'package:waylora/services/cloudinary_service.dart';
import 'package:waylora/services/user_service.dart';
import 'package:waylora/services/network_service.dart';


class ProfileController extends GetxController{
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
      Get.snackbar('prof_error'.tr, 'prof_load_failed'.tr);
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> updateProfile ({
    String? newFirstName,
    String? newLastName
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if(user == null || isGuest.value) {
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
          lastName: updates['lastName'] ?? lastName.value
      );

      firstName.value = updates['firstName'] ?? firstName.value;
      lastName.value = updates['lastName'] ?? lastName.value;

      Get.snackbar('prof_success'.tr, 'prof_updated'.tr);

      return true;
    } catch (e) {
      if (_networkService.isNetworkError(e)) {
        _networkService.showNoInternetMessage();
      } else {
        Get.snackbar(
          'prof_error'.tr,
          'prof_update_failed'.tr,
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
          imageQuality: 85);

      if (image == null) return;

      isUploadingImage.value = true;

      final uploadedUrl =
      await _cloudinaryService.uploadProfileImage(image);

      await _userService.updateUserProfile(
          uid: user.uid,
          firstName: firstName.value,
          lastName: lastName.value,
          photoUrl: uploadedUrl);

      photoUrl.value = uploadedUrl;

      Get.snackbar('prof_success'.tr, 'prof_photo_updated'.tr);
    } catch (e) {
      if (_networkService.isNetworkError(e)) {
        _networkService.showNoInternetMessage();
      } else {
        Get.snackbar(
          'prof_upload_error'.tr,
          errorText(e),
          duration: const Duration(seconds: 6),
        );
      }
    } finally {
      isUploadingImage.value = false;
    }
  }

  Future<void> removeProfileImage() async {
    final user = FirebaseAuth.instance.currentUser;

    if(user == null || isGuest.value) return;

    if (!await _networkService.checkConnection()) {
      return;
    }

    if(photoUrl.value.isEmpty) {
      Get.snackbar('prof_no_photo_title'.tr, 'prof_no_photo_msg'.tr);
      return;
    }

    try {
      isUploadingImage.value = true;

      await _userService.updateUserProfile(
          uid: user.uid,
          firstName: firstName.value,
          lastName: lastName.value,
          photoUrl: ''
      );
      photoUrl.value = '';

      Get.snackbar(
        'prof_success'.tr,
        'prof_photo_removed'.tr,
      );
    } catch (e) {
      Get.snackbar(
        'prof_error'.tr,
        'prof_photo_remove_failed'.tr,
      );
    } finally {
      isUploadingImage.value = false;
    }
  }

  Future<void> logout() async {
    try {
      isSaving.value = true;

      await _authService.logout();

      Get.offAllNamed('/login');
    } catch (e) {
      if (_networkService.isNetworkError(e)) {
        _networkService.showNoInternetMessage();
      } else {
        Get.snackbar(
          'prof_error'.tr,
          'prof_logout_failed'.tr,
        );
      }
    } finally {
      isSaving.value = false;
    }
  }

}