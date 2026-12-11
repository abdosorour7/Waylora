import 'package:get/get.dart';
import 'package:waylora/features/onboarding/presentation/bindings/onboarding_bindings.dart';
import 'package:waylora/features/onboarding/presentation/screens/interest_selection_screen.dart';
import 'package:waylora/features/onboarding/presentation/screens/language_selection_screen.dart';
import 'package:waylora/features/onboarding/presentation/screens/onboarding_screen.dart';

class OnboardingRoutes {
  OnboardingRoutes._();

  static const String language = '/language';
  static const String onboarding = '/onboarding';
  static const String interests = '/interests';

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: language,
      page: () => const LanguageSelectionScreen(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: onboarding,
      page: () => const OnboardingScreen(),
      binding: OnboardingBinding(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: interests,
      page: () => const InterestSelectionScreen(),
      binding: InterestBinding(),
      transition: Transition.rightToLeftWithFade,
    ),
  ];

  static const _fromSettings = {'fromSettings': true};

  static void openLanguageFromSettings() =>
      Get.toNamed(language, arguments: _fromSettings);

  static Future<dynamic> openInterestsFromSettings() =>
      Get.toNamed(interests, arguments: _fromSettings)!;

  static bool get isFromSettings =>
      (Get.arguments is Map) && (Get.arguments as Map)['fromSettings'] == true;
}
