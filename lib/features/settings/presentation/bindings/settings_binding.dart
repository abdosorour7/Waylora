import 'package:get/get.dart';
import 'package:waylora/features/settings/presentation/controllers/settings_controller.dart';
import '../../../../services/app_prefs.dart';
import '../../../onboarding/data/interest_repository.dart';

class SettingsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<InterestsRepository>(
          () => InterestsRepository(Get.find<AppPrefs>()),
      fenix: true,
    );
    Get.lazyPut<SettingsController>(
          () => SettingsController(
        Get.find<AppPrefs>(),
        Get.find<InterestsRepository>(),
      ),
    );
  }
}
