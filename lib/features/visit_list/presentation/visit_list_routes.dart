import 'package:get/get.dart';
import 'package:waylora/features/visit_list/presentation/screens/my_visit_list_screen.dart';

/// Route entry point for the My Visit List screen.
///
/// No per-route binding: [VisitListController] is app-wide and registered by
/// `VisitListBinding` as the app's initial binding.
class VisitListRoutes {
  VisitListRoutes._();

  static const String visitList = '/visit-list';

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: visitList,
      page: () => const MyVisitListScreen(),
      transition: Transition.fadeIn,
    ),
  ];

  static void open() => Get.toNamed(visitList);
}
