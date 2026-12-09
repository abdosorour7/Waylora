import 'package:get/get.dart';
import 'package:waylora/features/profile/presentation/screens/profile_screen.dart';
import 'package:waylora/features/profile/presentation/bindings/profile_binding.dart';

class ProfileRoutes {
  ProfileRoutes._();

  static const String profile = '/profile';

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: profile,
      page: () => const ProfileScreen(),
      binding: ProfileBinding(),
      transition: Transition.fadeIn,
    ),
  ];

  static void open() => Get.toNamed(profile);
}