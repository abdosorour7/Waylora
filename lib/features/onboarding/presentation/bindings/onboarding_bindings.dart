import 'package:get/get.dart';
import 'package:waylora/features/onboarding/presentation/controllers/interest_controller.dart';
import 'package:waylora/features/onboarding/presentation/controllers/onboarding_controller.dart';
import '../../../../services/app_prefs.dart';
import '../../data/interest_repository.dart';

class OnboardingBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<OnboardingController>(
          () => OnboardingController(Get.find<AppPrefs>()),
    );
  }
}

class InterestBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<InterestsRepository>(
          () => InterestsRepository(Get.find<AppPrefs>()),
      fenix: true,
    );
    Get.lazyPut<InterestController>(
          () => InterestController(Get.find<InterestsRepository>()),
    );
  }
}
