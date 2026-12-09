import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:waylora/services/auth_service.dart';
import 'package:waylora/services/cloudinary_service.dart';
import 'package:waylora/services/user_service.dart';

import '../../../../screens/auth/login_screen.dart';

class ProfileController extends GetxController{
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final CloudinaryService _cloudinaryService = CloudinaryService();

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

      final user = FirebaseAuth.instance.currentUser;

      if(user == null ) return;

      email.value = user.email ?? '';
      isGuest.value = user.isAnonymous;

      photoUrl.value = user.photoURL ?? '';

      if(user.isAnonymous) return;

      final profile = await _userService.getUserProfile(user.uid);

      if(profile == null) return;

      firstName.value = profile['firstName'] ?? '';
      lastName.value = profile['lastName'] ?? '';
      email.value = profile['email'] ?? '';
      photoUrl.value = profile['photoUrl'] ?? user.photoURL ?? '';
    } catch (e) {
      Get.snackbar('error', 'Failed to load profile');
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

      Get.snackbar('Success', 'Profile update successfully');

      return true;
    } catch (e) {
      Get.snackbar('Error', 'Failed to update profile.');
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> pickProfileImage() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || isGuest.value) return;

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
      
      Get.snackbar('Success', 'Profile picture updated.');
    } catch (e) {
      Get.snackbar('Error', 'Failed to upload profile picture.');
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
      Get.snackbar(
        'Error',
        'Failed to log out. Please try again.',
      );
    } finally {
      isSaving.value = false;
    }
  }

}