import 'package:get/get.dart';
import 'package:waylora/features/onboarding/presentation/onboarding_routes.dart';
import '../../data/interest_repository.dart';

class InterestController extends GetxController {
  InterestController(this._repository);

  final InterestsRepository _repository;

  final selected = <String>{}.obs;
  final isSaving = false.obs;

  late final bool fromSettings = OnboardingRoutes.isFromSettings;

  bool get canContinue => selected.isNotEmpty && !isSaving.value;

  @override
  void onInit() {
    super.onInit();
    selected.addAll(_repository.load());
  }

  void toggle(String id) {
    if (!selected.remove(id)) selected.add(id);
  }

  Future<void> submit() async {
    if (!canContinue) return;
    isSaving.value = true;
    try {
      await _repository.save(selected.toSet());
    } finally {
      isSaving.value = false;
    }
    if (fromSettings) {
      Get.back(result: true);
    } else {
      Get.offAllNamed(OnboardingRoutes.afterOnboarding);
    }
  }
}
