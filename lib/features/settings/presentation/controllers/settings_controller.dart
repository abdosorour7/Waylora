import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/onboarding/presentation/onboarding_routes.dart';
import 'package:waylora/services/auth_service.dart';
import 'package:waylora/theme/app_theme.dart';
import '../../../../services/app_prefs.dart';
import '../../../onboarding/data/interest_repository.dart';

class SettingsController extends GetxController {
  SettingsController(this._prefs, this._interests);

  final AppPrefs _prefs;
  final InterestsRepository _interests;

  late final nearbyAlerts = _prefs.nearbyAlertsEnabled.obs;
  late final interestsCount = _interests.load().length.obs;

  bool get isSignedIn => FirebaseAuth.instance.currentUser != null;

  Future<void> setNearbyAlerts(bool value) async {
    nearbyAlerts.value = value;
    await _prefs.setNearbyAlertsEnabled(value);
  }

  Future<void> editInterests() async {
    await OnboardingRoutes.openInterestsFromSettings();
    interestsCount.value = _interests.load().length;
  }

  Future<void> logout() async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: Text('settings_logout_confirm_title'.tr),
        content: Text('settings_logout_confirm_body'.tr),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('cancel'.tr),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text('settings_logout'.tr),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await AuthService().logout();
    Get.offAllNamed('/login');
  }
}
