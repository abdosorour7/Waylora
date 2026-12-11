import 'package:get/get.dart';
import 'package:waylora/features/settings/presentation/bindings/settings_binding.dart';
import 'package:waylora/features/settings/presentation/screens/settings_screen.dart';

class SettingsRoutes {
  SettingsRoutes._();

  static const String settings = '/settings';

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: settings,
      page: () => const SettingsScreen(),
      binding: SettingsBinding(),
      transition: Transition.rightToLeftWithFade,
    ),
  ];

  static void open() => Get.toNamed(settings);
}
