import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../services/app_prefs.dart';
import '../onboarding_routes.dart';

class OnboardingController extends GetxController {
  OnboardingController(this._prefs);

  final AppPrefs _prefs;

  static const pageCount = 3;

  final pageController = PageController();
  final currentPage = 0.obs;

  bool get isLastPage => currentPage.value == pageCount - 1;

  void onPageChanged(int index) => currentPage.value = index;

  Future<void> next() async {
    if (isLastPage) return finish();
    await pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> finish() async {
    await _prefs.setOnboardingDone();
    Get.offAllNamed(OnboardingRoutes.interests);
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}
