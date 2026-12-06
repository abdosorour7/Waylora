import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/presentation/bindings/map_binding.dart';
import 'package:waylora/features/map/presentation/controllers/map_controller.dart';
import 'package:waylora/features/map/presentation/screens/map_screen.dart';

class MapRoutes {
  MapRoutes._();

  static const String map = '/map';

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: map,
      page: () => const MapScreen(),
      binding: MapBinding(),
      transition: Transition.fadeIn,
    ),
  ];

  static void open({AttractionModel? attraction}) {
    Get.toNamed(
      map,
      arguments: MapLaunchArgs(attraction: attraction, autoRoute: false),
    );
  }

  static void openWithDestination(AttractionModel destination) {
    Get.toNamed(
      map,
      arguments: MapLaunchArgs(attraction: destination, autoRoute: true),
    );
  }
}