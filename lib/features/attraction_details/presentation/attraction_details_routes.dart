import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/presentation/bindings/attraction_details_binding.dart';
import 'package:waylora/features/attraction_details/presentation/screens/attraction_details_screen.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

class AttractionDetailsArgs {
  const AttractionDetailsArgs({
    required this.attraction,
    required this.tag,
  });

  final AttractionModel attraction;
  final String tag;
}

/// Route entry point for the Attraction Details feature.
///
/// Other features open the screen with [AttractionDetailsRoutes.open]
/// instead of hard-coding the route name.
class AttractionDetailsRoutes {
  AttractionDetailsRoutes._();

  static const String details = '/attraction-details';
  static int _instanceCounter = 0;

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: details,
      page: () => const AttractionDetailsScreen(),
      binding: AttractionDetailsBinding(),
      transition: Transition.cupertino,
    ),
  ];

  static void open(AttractionModel attraction) {
    final tag = '${attraction.id}_${++_instanceCounter}';
    // Passing a unique tag per push prevents GetX from reusing an earlier
    // AttractionDetailsController when preventDuplicates is false.
    Get.toNamed(
      details,
      arguments: AttractionDetailsArgs(attraction: attraction, tag: tag),
      preventDuplicates: false,
    );
  }
}