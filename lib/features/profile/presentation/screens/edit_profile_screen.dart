import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../theme/app_theme.dart';
import '../../../../screens/auth/login_screen.dart';
import '../controllers/profile_controller.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final ProfileController controller = Get.find<ProfileController>();

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;

  @override
  void initState() {
    super.initState();

    _firstNameController = TextEditingController(
      text: controller.firstName.value,
    );

    _lastNameController = TextEditingController(
      text: controller.lastName.value,
    );
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    final newFirstName = _firstNameController.text.trim();
    final newLastName = _lastNameController.text.trim();

    final firstNameChanged =
        newFirstName != controller.firstName.value;

    final lastNameChanged =
        newLastName != controller.lastName.value;

    if (!firstNameChanged && !lastNameChanged) {
      Get.snackbar(
        'No Changes',
        'You have not changed any information.',
      );
      return;
    }

    final success = await controller.updateProfile(
      newFirstName: firstNameChanged ? newFirstName : null,
      newLastName: lastNameChanged ? newLastName : null,
    );

    if (success && mounted) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Edit Profile',
          style: AppTextStyles.headlineMedium,
        ),
      ),
      body: Obx(() {
        // Guest users cannot edit their profile.
        if (controller.isGuest.value) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(
                AppSpacing.pageMargin,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 64,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Create an Account',
                    style: AppTextStyles.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'You need to create an account to edit your profile and upload a profile picture.',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Get.offAll(() => LoginScreen());
                      },
                      child: const Text(
                        'Sign In / Create Account',
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: Get.back,
                    child: const Text('Go Back'),
                  ),
                ],
              ),
            ),
          );
        }

        // Normal users (Email / Google).
        return SingleChildScrollView(
          padding: const EdgeInsets.all(
            AppSpacing.pageMargin,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profile Photo
                Obx(() {
                  final imageUrl = controller.photoUrl.value;
                  final isUploading =
                      controller.isUploadingImage.value;

                  return Center(
                    child: Column(
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            CircleAvatar(
                              radius: 55,
                              backgroundColor:
                              AppColors.primaryContainer,
                              backgroundImage:
                              imageUrl.isNotEmpty
                                  ? NetworkImage(imageUrl)
                                  : null,
                              child: imageUrl.isEmpty
                                  ? const Icon(
                                Icons.person,
                                size: 55,
                                color: AppColors.primary,
                              )
                                  : null,
                            ),
                            if (isUploading)
                              Container(
                                width: 110,
                                height: 110,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black26,
                                ),
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: AppSpacing.md,
                          children: [
                            TextButton.icon(
                              onPressed: isUploading
                                  ? null
                                  : controller.pickProfileImage,
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                              ),
                              label: const Text('Change Photo'),
                            ),
                            if (imageUrl.isNotEmpty)
                              TextButton.icon(
                                onPressed: isUploading
                                    ? null
                                    : controller.removeProfileImage,
                                icon: const Icon(
                                  Icons.delete_outline,
                                ),
                                label: const Text('Remove Photo'),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: AppSpacing.xl),

                // Personal Information
                Text(
                  'Personal Information',
                  style: AppTextStyles.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Update your personal details below.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // First Name
                Text(
                  'First Name',
                  style: AppTextStyles.labelLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _firstNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Enter your first name',
                    prefixIcon: Icon(
                      Icons.person_outline,
                    ),
                  ),
                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'First name is required';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: AppSpacing.lg),

                // Last Name
                Text(
                  'Last Name',
                  style: AppTextStyles.labelLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _lastNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Enter your last name',
                    prefixIcon: Icon(
                      Icons.person_outline,
                    ),
                  ),
                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Last name is required';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: AppSpacing.xl),

                // Save Changes
                Obx(
                      () => SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: controller.isSaving.value
                          ? null
                          : _saveChanges,
                      child: controller.isSaving.value
                          ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Text('Save Changes'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
