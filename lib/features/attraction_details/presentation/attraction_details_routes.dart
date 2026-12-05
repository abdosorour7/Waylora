import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/presentation/bindings/attraction_details_binding.dart';
import 'package:waylora/features/attraction_details/presentation/screens/attraction_details_screen.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

/// Route entry point for the Attraction Details feature.
///
/// Other features open the screen with [AttractionDetailsRoutes.open]
/// instead of hard-coding the route name.
class AttractionDetailsRoutes {
  AttractionDetailsRoutes._();

  static const String details = '/attraction-details';

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: details,
      page: () => const AttractionDetailsScreen(),
      binding: AttractionDetailsBinding(),
      transition: Transition.cupertino,
    ),
  ];

  static void open(AttractionModel attraction) {
    // `preventDuplicates: false` allows opening another attraction from
    // inside a details page (e.g. a future "Nearby places" section).
    Get.toNamed(details, arguments: attraction, preventDuplicates: false);
  }
}
